import { verifyFirebaseUser } from '../lib/firebase_verify.js';
import { applyCorsHeaders, handleDeleteRequest } from '../lib/signer_core.js';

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

  let parsedBody = req.body;
  if (typeof req.body === 'string') {
    try {
      parsedBody = JSON.parse(req.body || '{}');
    } catch {
      return res.status(400).json({ error: 'Invalid JSON request body.' });
    }
  }

  const result = await handleDeleteRequest({
    headers: req.headers,
    body: parsedBody,
    verifyUser: verifyFirebaseUser,
  });

  return res.status(result.status).json(result.body);
}
