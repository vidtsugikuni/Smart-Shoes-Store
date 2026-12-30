import http from 'node:http';
import {
  calculateTrustedOrderQuote,
  handleGenerateDeliveryOtp,
  handleVerifyDeliveryOtp,
} from './lib/delivery_core.js';
import { createFirestoreDeliveryStore } from './lib/delivery_firestore.js';
import { verifyFirebaseUser } from './lib/firebase_verify.js';
import { checkRateLimit, getClientIp } from './lib/rate_limit.js';
import {
  applyCorsHeaders,
  extractBearerToken,
  handleDeleteRequest,
  handleSignRequest,
} from './lib/signer_core.js';

const PORT = Number(process.env.PORT || 8787);

function readJsonBody(req) {
  return new Promise((resolve, reject) => {
    let raw = '';
    req.on('data', (chunk) => {
      raw += chunk;
      if (raw.length > 1024 * 64) {
        reject(new Error('Request payload too large.'));
      }
    });
    req.on('end', () => {
      if (!raw.trim()) return resolve({});
      try {
        resolve(JSON.parse(raw));
      } catch {
        reject(new Error('Invalid JSON payload.'));
      }
    });
    req.on('error', reject);
  });
}

const server = http.createServer(async (req, res) => {
  const corsAllowed = applyCorsHeaders(req, res);
  if (!corsAllowed) {
    res.writeHead(403, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify({ error: 'Origin not allowed by CORS policy.' }));
    return;
  }

  if (req.method === 'OPTIONS') {
    res.writeHead(204);
    res.end();
    return;
  }

  const urlPath = (req.url || '').split('?')[0];

  if (req.method === 'GET' && (urlPath === '/health' || urlPath === '/api/health')) {
    const hasCloudName = Boolean((process.env.CLOUDINARY_CLOUD_NAME || '').trim());
    const hasApiKey = Boolean((process.env.CLOUDINARY_API_KEY || '').trim());
    const hasApiSecret = Boolean((process.env.CLOUDINARY_API_SECRET || '').trim());
    const hasCloudinary = hasCloudName && hasApiKey && hasApiSecret;
    const hasFirebase = Boolean(
      (process.env.FIREBASE_SERVICE_ACCOUNT_JSON || '').trim() ||
        ((process.env.FIREBASE_PROJECT_ID || '').trim() &&
          (process.env.FIREBASE_CLIENT_EMAIL || '').trim() &&
          (process.env.FIREBASE_PRIVATE_KEY || '').trim())
    );
    const missingEnvVars = [
      ...(!hasCloudName ? ['CLOUDINARY_CLOUD_NAME'] : []),
      ...(!hasApiKey ? ['CLOUDINARY_API_KEY'] : []),
      ...(!hasApiSecret ? ['CLOUDINARY_API_SECRET'] : []),
      ...(!hasFirebase ? ['FIREBASE_SERVICE_ACCOUNT_JSON'] : []),
    ];
    res.writeHead(200, { 'Content-Type': 'application/json' });
    res.end(
      JSON.stringify({
        ok: true,
        service: 'm3-shoes-cloudinary-signer',
        cloudinaryConfigured: hasCloudinary,
        firebaseAdminConfigured: hasFirebase,
        missingEnvVars,
      })
    );
    return;
  }

  if (req.method !== 'POST') {
    res.writeHead(405, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify({ error: 'Method not allowed. Use POST.' }));
    return;
  }

  const rate = checkRateLimit(`${getClientIp(req)}:${urlPath}`, { limit: 60, windowMs: 60_000 });
  if (!rate.allowed) {
    res.writeHead(429, {
      'Content-Type': 'application/json',
      'Retry-After': String(rate.retryAfterSec),
    });
    res.end(JSON.stringify({ error: 'Too many requests. Please slow down and try again.' }));
    return;
  }

  try {
    const body = await readJsonBody(req);
    let result;
    if (urlPath === '/api/cloudinary-sign') {
      result = await handleSignRequest({
        headers: req.headers,
        body,
        verifyUser: verifyFirebaseUser,
      });
    } else if (urlPath === '/api/cloudinary-delete') {
      result = await handleDeleteRequest({
        headers: req.headers,
        body,
        verifyUser: verifyFirebaseUser,
      });
    } else if (urlPath === '/api/delivery-otp') {
      const token = extractBearerToken(req.headers);
      if (!token) {
        result = { status: 401, body: { error: 'Missing Authorization Bearer token.' } };
      } else {
        const action = String(body?.action || '').trim().toLowerCase();
        if (action !== 'generate' && action !== 'verify') {
          result = { status: 400, body: { error: 'Invalid action. Use "generate" or "verify".' } };
        } else {
          const store = createFirestoreDeliveryStore();
          result =
            action === 'generate'
              ? await handleGenerateDeliveryOtp({
                  headers: req.headers,
                  body,
                  verifyUser: verifyFirebaseUser,
                  store,
                })
              : await handleVerifyDeliveryOtp({
                  headers: req.headers,
                  body,
                  verifyUser: verifyFirebaseUser,
                  store,
                });
        }
      }
    } else if (urlPath === '/api/order-quote') {
      const token = extractBearerToken(req.headers);
      if (!token) {
        result = { status: 401, body: { error: 'Authentication required.' } };
      } else {
        await verifyFirebaseUser(token);
        const store = createFirestoreDeliveryStore();
        const { resolvedItems, zoneId, zoneName, zoneFee, freeThreshold } =
          await store.resolveQuoteInputs(body?.items, body?.zoneId);
        const q = calculateTrustedOrderQuote({
          items: resolvedItems,
          zoneFee,
          freeShippingThreshold: freeThreshold,
          promoCode: body?.promoCode,
        });
        result = q.ok
          ? {
              status: 200,
              body: { ...q.quote, zoneId, zoneName, freeShippingThreshold: freeThreshold },
            }
          : { status: q.status, body: { error: q.error } };
      }
    } else {
      result = { status: 404, body: { error: 'Not found.' } };
    }

    res.writeHead(result.status, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify(result.body));
  } catch (err) {
    res.writeHead(400, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify({ error: err.message }));
  }
});

server.listen(PORT, () => {
  console.log(`M3 Shoes Cloudinary Signer listening on http://localhost:${PORT}`);
});
