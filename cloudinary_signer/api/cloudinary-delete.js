import { verifyFirebaseUser } from '../lib/firebase_verify.js';
import { handleDeleteRequest } from '../lib/signer_core.js';

export default async function handler(req, res) {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'POST, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization');

  if (req.method === 'OPTIONS') {
    return res.status(204).end();
  }
  if (req.method !== 'POST') {
    return res.status(405).json({ error: 'Method not allowed. Use POST.' });
  }

  const result = await handleDeleteRequest({
    headers: req.headers,
    body: typeof req.body === 'string' ? JSON.parse(req.body || '{}') : req.body,
    verifyUser: verifyFirebaseUser,
  });

  return res.status(result.status).json(result.body);
}
