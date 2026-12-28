import { verifyFirebaseUser } from '../lib/firebase_verify.js';
import {
  handleGenerateDeliveryOtp,
  handleVerifyDeliveryOtp,
} from '../lib/delivery_core.js';
import { createFirestoreDeliveryStore } from '../lib/delivery_firestore.js';
import { applyCorsHeaders, extractBearerToken } from '../lib/signer_core.js';

export default async function handler(req, res) {
  const corsAllowed = applyCorsHeaders(req, res);
  if (!corsAllowed) {
    return res.status(403).json({ error: 'Origin not allowed by CORS policy.' });
  }
  if (req.method === 'OPTIONS') {
    return res.status(204).end();
  }
  if (req.method !== 'POST') {
    return res.status(405).json({ error: 'Method not allowed. Use POST.' });
  }

  const token = extractBearerToken(req.headers);
  if (!token) {
    return res.status(401).json({ error: 'Missing Authorization Bearer token.' });
  }

  let body = req.body;
  if (typeof req.body === 'string') {
    try {
      body = JSON.parse(req.body || '{}');
    } catch {
      return res.status(400).json({ error: 'Invalid JSON request body.' });
    }
  }

  const action = String(body?.action || '').trim().toLowerCase();
  if (action !== 'generate' && action !== 'verify') {
    return res.status(400).json({ error: 'Invalid action. Use "generate" or "verify".' });
  }

  let store;
  try {
    store = createFirestoreDeliveryStore();
  } catch (err) {
    return res.status(500).json({ error: err.message });
  }

  const result =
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

  return res.status(result.status).json(result.body);
}
