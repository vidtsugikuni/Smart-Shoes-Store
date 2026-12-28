import crypto from 'node:crypto';
import { extractBearerToken } from './signer_core.js';

export const OTP_LENGTH = 6;
export const OTP_TTL_MS = 30 * 60 * 1000; // 30 minutes
export const OTP_MAX_ATTEMPTS = 5;

export const FREE_DELIVERY_THRESHOLD = 80.0;
export const VIP_DISCOUNT_THRESHOLD = 150.0;
export const VIP_DISCOUNT_RATE = 0.10;

export const DEFAULT_DELIVERY_ZONES = {
  phnom_penh: { id: 'phnom_penh', name: 'Phnom Penh', fee: 1.5 },
  nearby: { id: 'nearby', name: 'Nearby Areas (Kandal / Ta Khmau)', fee: 2.5 },
  provinces: { id: 'provinces', name: 'Other Provinces', fee: 3.0 },
};

/**
 * Generates a cryptographically strong 6-digit numeric OTP string.
 */
export function generateNumericOtp() {
  return String(crypto.randomInt(100000, 1000000));
}

/**
 * Hashes an OTP with a per-code random salt using SHA-256.
 */
export function hashOtp(code, salt = crypto.randomBytes(16).toString('hex')) {
  const hash = crypto
    .createHash('sha256')
    .update(`${salt}:${String(code).trim()}`)
    .digest('hex');
  return { salt, hash };
}

/**
 * Constant-time OTP verification against stored salt + SHA-256 hash.
 */
export function verifyOtpHash(code, salt, expectedHash) {
  if (!code || !salt || !expectedHash) return false;
  const computed = hashOtp(code, salt).hash;
  const a = Buffer.from(computed, 'hex');
  const b = Buffer.from(String(expectedHash), 'hex');
  if (a.length !== b.length) return false;
  return crypto.timingSafeEqual(a, b);
}

/**
 * Authoritative order total calculator (matches Flutter CartTotals & configurable zones).
 */
export function calculateTrustedOrderQuote({
  items = [],
  zoneFee = 1.5,
  freeShippingThreshold = FREE_DELIVERY_THRESHOLD,
  promoCode = '',
}) {
  if (!Array.isArray(items) || items.length === 0) {
    return { ok: false, status: 400, error: 'Order must contain at least one item.' };
  }

  let subtotal = 0;
  for (const item of items) {
    const price = Number(item.price);
    const qty = Number(item.quantity);
    if (!Number.isFinite(price) || price < 0 || !Number.isInteger(qty) || qty <= 0) {
      return { ok: false, status: 400, error: 'Invalid item price or quantity.' };
    }
    subtotal += price * qty;
  }
  subtotal = Number(subtotal.toFixed(2));

  const safeZoneFee = Math.max(0, Number(zoneFee) || 0);
  const safeThreshold = Math.max(0, Number(freeShippingThreshold) || FREE_DELIVERY_THRESHOLD);

  let deliveryFee = subtotal >= safeThreshold ? 0 : safeZoneFee;
  let discount =
    subtotal >= VIP_DISCOUNT_THRESHOLD
      ? Number((subtotal * VIP_DISCOUNT_RATE).toFixed(2))
      : 0;

  const code = String(promoCode || '').trim().toUpperCase();
  let appliedPromo = null;
  let promoMessage = null;

  if (code) {
    if (code === 'STEP10') {
      appliedPromo = 'STEP10';
      promoMessage = 'STEP10 applied (10% off)';
      discount = Number((discount + subtotal * 0.10).toFixed(2));
    } else if (code === 'FREESHIP') {
      appliedPromo = 'FREESHIP';
      promoMessage = 'FREESHIP applied (Free Delivery)';
      deliveryFee = 0;
    } else if (code === 'SMART20') {
      if (subtotal >= 100) {
        appliedPromo = 'SMART20';
        promoMessage = 'SMART20 applied ($20 off)';
        discount = Number((discount + 20.0).toFixed(2));
      } else {
        promoMessage = 'SMART20 requires $100+ subtotal';
      }
    } else {
      promoMessage = 'Invalid promo code';
    }
  }

  const total = Number(Math.max(0, subtotal + deliveryFee - discount).toFixed(2));
  return {
    ok: true,
    status: 200,
    quote: {
      subtotal,
      discount,
      deliveryFee: Number(deliveryFee.toFixed(2)),
      total,
      freeDeliveryApplied: deliveryFee === 0,
      promoCode: appliedPromo,
      promoMessage,
    },
  };
}

/**
 * Generates or regenerates a 6-digit delivery OTP on the backend.
 * Plaintext code is returned ONLY to the order owner (customer) or admin — NEVER drivers.
 */
export async function handleGenerateDeliveryOtp({
  headers,
  body,
  verifyUser,
  store,
  nowMs = () => Date.now(),
  otpGenerator = generateNumericOtp,
}) {
  const token = extractBearerToken(headers);
  if (!token) {
    return { status: 401, body: { error: 'Missing Authorization Bearer token.' } };
  }

  let user;
  try {
    user = await verifyUser(token);
  } catch (err) {
    return { status: 401, body: { error: `Invalid Firebase token: ${err.message}` } };
  }

  const orderId = String(body?.orderId || '').trim();
  if (!orderId) {
    return { status: 400, body: { error: 'orderId is required.' } };
  }

  const order = await store.getOrder(orderId);
  if (!order) {
    return { status: 404, body: { error: 'Order not found.' } };
  }

  // Strictly block drivers and unrelated customers from generating or reading the OTP.
  const isOwner = order.userId === user.uid;
  const isAdmin = user.role === 'admin';
  if (!isOwner && !isAdmin) {
    return {
      status: 403,
      body: { error: 'Forbidden: Only the order customer or administrator can access the delivery code.' },
    };
  }

  if (['Delivered', 'Cancelled', 'Returned'].includes(order.status)) {
    return {
      status: 409,
      body: { error: `Cannot generate delivery OTP for an order with status "${order.status}".` },
    };
  }

  const code = otpGenerator();
  const { salt, hash } = hashOtp(code);
  const now = nowMs();
  const expiresAtMs = now + OTP_TTL_MS;

  await store.saveOtpRecord(orderId, {
    orderId,
    customerId: order.userId,
    driverId: order.driverId || null,
    codeHash: hash,
    salt,
    attempts: 0,
    maxAttempts: OTP_MAX_ATTEMPTS,
    used: false,
    createdAtMs: now,
    expiresAtMs,
  });

  return {
    status: 200,
    body: {
      orderId,
      code,
      otp: code,
      expiresAt: new Date(expiresAtMs).toISOString(),
      ttlMinutes: Math.round(OTP_TTL_MS / 60000),
    },
  };
}

/**
 * Verifies a 6-digit delivery OTP submitted by the assigned driver (or admin),
 * confirms COD cash collection if required, marks Delivered atomically,
 * prevents duplicate confirmation/reuse and duplicate COD collection, and stops GPS tracking.
 */
export async function handleVerifyDeliveryOtp({
  headers,
  body,
  verifyUser,
  store,
  nowMs = () => Date.now(),
}) {
  const token = extractBearerToken(headers);
  if (!token) {
    return { status: 401, body: { error: 'Missing Authorization Bearer token.' } };
  }

  let user;
  try {
    user = await verifyUser(token);
  } catch (err) {
    return { status: 401, body: { error: `Invalid Firebase token: ${err.message}` } };
  }

  const orderId = String(body?.orderId || '').trim();
  const code = String(body?.code ?? body?.otp ?? '').trim();
  if (!orderId || !/^\d{6}$/.test(code)) {
    return { status: 400, body: { error: 'A valid orderId and 6-digit OTP code are required.' } };
  }

  const order = await store.getOrder(orderId);
  if (!order) {
    return { status: 404, body: { error: 'Order not found.' } };
  }

  const isAdmin = user.role === 'admin';
  const isAssignedDriver = user.role === 'driver' && order.driverId === user.uid;
  if (!isAdmin && !isAssignedDriver) {
    return {
      status: 403,
      body: { error: 'Forbidden: Only the assigned driver or an administrator can confirm delivery.' },
    };
  }

  const currentStatus = String(order.deliveryStatus || order.status || 'Pending').trim();
  if (currentStatus === 'Delivered' || order.status === 'Delivered') {
    return {
      status: 409,
      body: { error: 'Order has already been confirmed as Delivered.' },
    };
  }
  if (['Cancelled', 'Returned'].includes(currentStatus) || ['Cancelled', 'Returned'].includes(order.status)) {
    return {
      status: 409,
      body: { error: `Cannot confirm delivery for a "${currentStatus}" order.` },
    };
  }
  if (!isAdmin && !['Picked Up', 'Out for Delivery', 'Shipping'].includes(currentStatus)) {
    return {
      status: 409,
      body: {
        error: `Order must be Picked Up or Out for Delivery before OTP confirmation (current status: "${currentStatus}").`,
      },
    };
  }

  // Enforce payment rules:
  // - COD orders require explicit driver confirmation of cash collected and block duplicate COD collection.
  // - Non-COD (ABA/ACLEDA) orders must NOT double-collect cash and must be Paid before completion.
  const isCod =
    String(order.paymentMethod || '').toLowerCase().includes('cash on delivery') ||
    String(order.paymentMethod || '').toLowerCase() === 'cod';
  const codConfirmed = Boolean(body?.codCollected);
  const rawCodAmount = body?.codAmountCollected ?? body?.codCollectedAmount;
  const codAmount = rawCodAmount !== undefined ? Number(rawCodAmount) : 0;

  if (isCod) {
    if (order.codCollectedAt || Number(order.codCollectedAmount || 0) > 0) {
      return {
        status: 409,
        body: { error: 'Cash On Delivery has already been collected for this order.' },
      };
    }
    if (!codConfirmed) {
      return {
        status: 400,
        body: { error: 'Driver must confirm Cash On Delivery cash collection before completing delivery.' },
      };
    }
    const expectedTotal = Number(order.total || 0);
    if (!Number.isFinite(codAmount) || codAmount + 0.01 < expectedTotal) {
      return {
        status: 400,
        body: {
          error: `Collected COD amount ($${codAmount.toFixed(2)}) is less than order total ($${expectedTotal.toFixed(2)}).`,
        },
      };
    }
  } else if (order.paymentStatus !== 'Paid') {
    return {
      status: 409,
      body: {
        error: `Prepaid bank order (${order.paymentMethod}) has payment status "${order.paymentStatus}". Admin must verify payment before delivery completion.`,
      },
    };
  }

  const otpRecord = await store.getOtpRecord(orderId);
  if (!otpRecord) {
    return {
      status: 404,
      body: { error: 'No active delivery OTP exists for this order. Ask the customer to generate one.' },
    };
  }
  if (otpRecord.used) {
    return { status: 409, body: { error: 'This delivery OTP has already been used.' } };
  }
  const now = nowMs();
  if (now > Number(otpRecord.expiresAtMs || 0)) {
    return {
      status: 410,
      body: { error: 'Delivery OTP has expired. Ask the customer to regenerate a new 6-digit code.' },
    };
  }
  const maxAttempts = Number(otpRecord.maxAttempts || OTP_MAX_ATTEMPTS);
  const attempts = Number(otpRecord.attempts || 0);
  if (attempts >= maxAttempts) {
    return {
      status: 429,
      body: { error: 'Maximum OTP verification attempts exceeded. Ask the customer to generate a new code.' },
    };
  }

  const valid = verifyOtpHash(code, otpRecord.salt, otpRecord.codeHash);
  if (!valid) {
    const nextAttempts = await store.incrementOtpAttempts(orderId);
    const remaining = Math.max(0, maxAttempts - nextAttempts);
    return {
      status: 400,
      body: {
        error:
          remaining > 0
            ? `Incorrect delivery OTP. ${remaining} attempt(s) remaining.`
            : 'Incorrect delivery OTP. Maximum attempts reached; customer must regenerate a new code.',
        attemptsRemaining: remaining,
      },
    };
  }

  const deliveredAtIso = new Date(now).toISOString();
  const note = String(body?.notes || '').trim();
  const result = await store.completeDeliveryAtomically({
    orderId,
    driverId: order.driverId || user.uid,
    verifiedByUid: user.uid,
    verifiedByRole: user.role,
    deliveredAtIso,
    isCod,
    codAmountCollected: isCod ? Number(codAmount.toFixed(2)) : 0,
    notes: note || 'Verified with 6-digit customer delivery OTP.',
  });

  const collected = isCod ? Number(codAmount.toFixed(2)) : 0;
  return {
    status: 200,
    body: {
      verified: true,
      orderId,
      status: 'Delivered',
      deliveryStatus: 'Delivered',
      paymentStatus: isCod ? 'Paid' : order.paymentStatus,
      deliveredAt: deliveredAtIso,
      driverId: order.driverId || user.uid,
      codCollected: collected,
      codCollectedAmount: collected,
      ...result,
    },
  };
}
