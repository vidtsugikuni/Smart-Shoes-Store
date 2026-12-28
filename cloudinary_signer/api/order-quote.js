import { calculateTrustedOrderQuote } from '../lib/delivery_core.js';
import { createFirestoreDeliveryStore } from '../lib/delivery_firestore.js';
import { verifyFirebaseUser } from '../lib/firebase_verify.js';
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
    return res.status(401).json({ error: 'Authentication required to validate order totals.' });
  }
  try {
    await verifyFirebaseUser(token);
  } catch (err) {
    return res.status(401).json({ error: `Invalid Firebase token: ${err.message}` });
  }

  let body = req.body;
  if (typeof req.body === 'string') {
    try {
      body = JSON.parse(req.body || '{}');
    } catch {
      return res.status(400).json({ error: 'Invalid JSON request body.' });
    }
  }

  try {
    const store = createFirestoreDeliveryStore();
    const { resolvedItems, zoneId, zoneName, zoneFee, freeThreshold } =
      await store.resolveQuoteInputs(body?.items, body?.zoneId);
    const quoteResult = calculateTrustedOrderQuote({
      items: resolvedItems,
      zoneFee,
      freeShippingThreshold: freeThreshold,
      promoCode: body?.promoCode,
    });
    if (!quoteResult.ok) {
      return res.status(quoteResult.status).json({ error: quoteResult.error });
    }
    return res.status(200).json({
      ...quoteResult.quote,
      zoneId,
      zoneName,
      freeShippingThreshold: freeThreshold,
    });
  } catch (err) {
    return res.status(400).json({ error: err.message });
  }
}
