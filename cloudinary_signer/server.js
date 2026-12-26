import http from 'node:http';
import { verifyFirebaseUser } from './lib/firebase_verify.js';
import { handleDeleteRequest, handleSignRequest } from './lib/signer_core.js';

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
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'POST, GET, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization');

  if (req.method === 'OPTIONS') {
    res.writeHead(204);
    res.end();
    return;
  }

  const urlPath = (req.url || '').split('?')[0];

  if (req.method === 'GET' && urlPath === '/health') {
    res.writeHead(200, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify({ ok: true, service: 'm3-shoes-cloudinary-signer' }));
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
