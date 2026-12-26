import http from 'node:http';
import { verifyFirebaseUser } from './lib/firebase_verify.js';
import {
  applyCorsHeaders,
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
    res.writeHead(200, { 'Content-Type': 'application/json' });
    res.end(
      JSON.stringify({
        ok: true,
        service: 'm3-shoes-cloudinary-signer',
        cloudinaryConfigured: Boolean(
          process.env.CLOUDINARY_CLOUD_NAME &&
            process.env.CLOUDINARY_API_KEY &&
            process.env.CLOUDINARY_API_SECRET
        ),
        firebaseAdminConfigured: Boolean(
          process.env.FIREBASE_SERVICE_ACCOUNT_JSON ||
            (process.env.FIREBASE_PROJECT_ID &&
              process.env.FIREBASE_CLIENT_EMAIL &&
              process.env.FIREBASE_PRIVATE_KEY)
        ),
      })
    );
    return;
  }

  if (req.method !== 'POST') {
    res.writeHead(405, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify({ error: 'Method not allowed. Use POST.' }));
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
