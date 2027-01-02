import assert from 'node:assert/strict';
import test from 'node:test';
import {
  OTP_TTL_MS,
  calculateTrustedOrderQuote,
  handleGenerateDeliveryOtp,
  handleVerifyDeliveryOtp,
} from '../lib/delivery_core.js';
import { checkRateLimit, resetRateLimiter } from '../lib/rate_limit.js';
import { parseServiceAccountConfig } from '../lib/firebase_verify.js';

const fakeVerify = async (token) => {
  if (token === 'admin-jwt') return { uid: 'admin-1', role: 'admin' };
  if (token === 'driver-jwt') return { uid: 'driver-1', role: 'driver' };
  if (token === 'other-driver-jwt') return { uid: 'driver-2', role: 'driver' };
  if (token === 'cust-jwt') return { uid: 'cust-1', role: 'customer' };
  if (token === 'other-cust-jwt') return { uid: 'cust-2', role: 'customer' };
  throw new Error('Invalid token');
};

function createMemoryStore(initialOrders = {}) {
  const orders = structuredClone(initialOrders);
  const otps = {};
  return {
    orders,
    otps,
    async getOrder(id) {
      return orders[id] || null;
    },
    async getOtpRecord(id) {
      return otps[id] || null;
    },
    async saveOtpRecord(id, rec) {
      otps[id] = structuredClone(rec);
    },
    async incrementOtpAttempts(id) {
      otps[id].attempts = (otps[id].attempts || 0) + 1;
      return otps[id].attempts;
    },
    async completeDeliveryAtomically({
      orderId,
      driverId,
      deliveredAtIso,
      isCod,
      codAmountCollected,
    }) {
      orders[orderId].status = 'Delivered';
      orders[orderId].deliveryStatus = 'Delivered';
      orders[orderId].deliveredAt = deliveredAtIso;
      orders[orderId].deliveredByDriverId = driverId;
      if (isCod) {
        orders[orderId].paymentStatus = 'Paid';
        orders[orderId].codCollectedAmount = codAmountCollected;
      }
      otps[orderId].used = true;
      return { trackingStopped: true };
    },
  };
}

test('customer generates 6-digit OTP; driver and other customers are blocked (403)', async () => {
  const store = createMemoryStore({
    'SSS-100': {
      userId: 'cust-1',
      driverId: 'driver-1',
      status: 'Out for Delivery',
      paymentMethod: 'Cash On Delivery',
      paymentStatus: 'Unpaid',
      total: 65.0,
    },
  });

  // Driver MUST NOT be able to generate or see customer OTP
  const driverAttempt = await handleGenerateDeliveryOtp({
    headers: { authorization: 'Bearer driver-jwt' },
    body: { orderId: 'SSS-100' },
    verifyUser: fakeVerify,
    store,
  });
  assert.equal(driverAttempt.status, 403);

  // Unrelated customer blocked
  const otherCust = await handleGenerateDeliveryOtp({
    headers: { authorization: 'Bearer other-cust-jwt' },
    body: { orderId: 'SSS-100' },
    verifyUser: fakeVerify,
    store,
  });
  assert.equal(otherCust.status, 403);

  // Order owner generates hashed OTP successfully
  const ok = await handleGenerateDeliveryOtp({
    headers: { authorization: 'Bearer cust-jwt' },
    body: { orderId: 'SSS-100' },
    verifyUser: fakeVerify,
    store,
    otpGenerator: () => '482910',
  });
  assert.equal(ok.status, 200);
  assert.equal(ok.body.code, '482910');
  // Plaintext code is NEVER persisted in stored record
  assert.equal(store.otps['SSS-100'].code, undefined);
  assert.ok(store.otps['SSS-100'].codeHash);
});

test('driver confirms COD delivery with valid OTP and prevents duplicate confirmation', async () => {
  const store = createMemoryStore({
    'SSS-COD1': {
      userId: 'cust-1',
      driverId: 'driver-1',
      status: 'Out for Delivery',
      paymentMethod: 'Cash On Delivery',
      paymentStatus: 'Unpaid',
      total: 79.5,
    },
  });

  await handleGenerateDeliveryOtp({
    headers: { authorization: 'Bearer cust-jwt' },
    body: { orderId: 'SSS-COD1' },
    verifyUser: fakeVerify,
    store,
    otpGenerator: () => '123456',
  });

  // Missing COD confirmation blocked (400)
  const noCod = await handleVerifyDeliveryOtp({
    headers: { authorization: 'Bearer driver-jwt' },
    body: { orderId: 'SSS-COD1', code: '123456', codCollected: false },
    verifyUser: fakeVerify,
    store,
  });
  assert.equal(noCod.status, 400);

  // Wrong driver blocked (403)
  const wrongDriver = await handleVerifyDeliveryOtp({
    headers: { authorization: 'Bearer other-driver-jwt' },
    body: {
      orderId: 'SSS-COD1',
      code: '123456',
      codCollected: true,
      codAmountCollected: 79.5,
    },
    verifyUser: fakeVerify,
    store,
  });
  assert.equal(wrongDriver.status, 403);

  // Assigned driver succeeds
  const verified = await handleVerifyDeliveryOtp({
    headers: { authorization: 'Bearer driver-jwt' },
    body: {
      orderId: 'SSS-COD1',
      code: '123456',
      codCollected: true,
      codAmountCollected: 79.5,
    },
    verifyUser: fakeVerify,
    store,
  });
  assert.equal(verified.status, 200);
  assert.equal(verified.body.status, 'Delivered');
  assert.equal(verified.body.codCollected, 79.5);
  assert.equal(store.orders['SSS-COD1'].paymentStatus, 'Paid');

  // Duplicate confirmation rejected (409)
  const dup = await handleVerifyDeliveryOtp({
    headers: { authorization: 'Bearer driver-jwt' },
    body: {
      orderId: 'SSS-COD1',
      code: '123456',
      codCollected: true,
      codAmountCollected: 79.5,
    },
    verifyUser: fakeVerify,
    store,
  });
  assert.equal(dup.status, 409);
});

test('handles incorrect OTP attempt limits and expired OTP rejection', async () => {
  const store = createMemoryStore({
    'SSS-EXP': {
      userId: 'cust-1',
      driverId: 'driver-1',
      status: 'Out for Delivery',
      paymentMethod: 'ABA Bank (KHQR / ABA Pay)',
      paymentStatus: 'Paid',
      total: 120.0,
    },
  });

  const t0 = 1700000000000;
  await handleGenerateDeliveryOtp({
    headers: { authorization: 'Bearer cust-jwt' },
    body: { orderId: 'SSS-EXP' },
    verifyUser: fakeVerify,
    store,
    nowMs: () => t0,
    otpGenerator: () => '999888',
  });

  // Wrong OTP decrements remaining attempts
  const wrong = await handleVerifyDeliveryOtp({
    headers: { authorization: 'Bearer driver-jwt' },
    body: { orderId: 'SSS-EXP', code: '000000' },
    verifyUser: fakeVerify,
    store,
    nowMs: () => t0 + 1000,
  });
  assert.equal(wrong.status, 400);
  assert.equal(wrong.body.attemptsRemaining, 4);

  // Expired OTP rejected with 410 Gone
  const expired = await handleVerifyDeliveryOtp({
    headers: { authorization: 'Bearer driver-jwt' },
    body: { orderId: 'SSS-EXP', code: '999888' },
    verifyUser: fakeVerify,
    store,
    nowMs: () => t0 + OTP_TTL_MS + 1000,
  });
  assert.equal(expired.status, 410);
});

test('prepaid ABA/ACLEDA order requires Paid status and never double-collects cash', async () => {
  const store = createMemoryStore({
    'SSS-ABA-UNPAID': {
      userId: 'cust-1',
      driverId: 'driver-1',
      status: 'Out for Delivery',
      paymentMethod: 'ABA Bank (KHQR / ABA Pay)',
      paymentStatus: 'Awaiting Verification',
      total: 149.99,
    },
    'SSS-ABA-PAID': {
      userId: 'cust-1',
      driverId: 'driver-1',
      status: 'Out for Delivery',
      paymentMethod: 'ABA Bank (KHQR / ABA Pay)',
      paymentStatus: 'Paid',
      total: 149.99,
    },
  });

  await handleGenerateDeliveryOtp({
    headers: { authorization: 'Bearer cust-jwt' },
    body: { orderId: 'SSS-ABA-UNPAID' },
    verifyUser: fakeVerify,
    store,
    otpGenerator: () => '111222',
  });
  const blocked = await handleVerifyDeliveryOtp({
    headers: { authorization: 'Bearer driver-jwt' },
    body: { orderId: 'SSS-ABA-UNPAID', code: '111222' },
    verifyUser: fakeVerify,
    store,
  });
  assert.equal(blocked.status, 409);

  await handleGenerateDeliveryOtp({
    headers: { authorization: 'Bearer cust-jwt' },
    body: { orderId: 'SSS-ABA-PAID' },
    verifyUser: fakeVerify,
    store,
    otpGenerator: () => '333444',
  });
  const ok = await handleVerifyDeliveryOtp({
    headers: { authorization: 'Bearer driver-jwt' },
    body: { orderId: 'SSS-ABA-PAID', code: '333444' },
    verifyUser: fakeVerify,
    store,
  });
  assert.equal(ok.status, 200);
  assert.equal(ok.body.codCollected, 0);
});

test('calculateTrustedOrderQuote enforces zone fees, $80+ free shipping, and promo codes', () => {
  const pp = calculateTrustedOrderQuote({
    items: [{ price: 50, quantity: 1 }],
    zoneFee: 1.5,
  });
  assert.equal(pp.quote.deliveryFee, 1.5);
  assert.equal(pp.quote.total, 51.5);

  const provinceFree = calculateTrustedOrderQuote({
    items: [{ price: 90, quantity: 1 }],
    zoneFee: 3.0,
  });
  assert.equal(provinceFree.quote.deliveryFee, 0);
  assert.equal(provinceFree.quote.total, 90.0);

  const promoFreeShip = calculateTrustedOrderQuote({
    items: [{ price: 40, quantity: 1 }],
    zoneFee: 2.5,
    promoCode: 'FREESHIP',
  });
  assert.equal(promoFreeShip.quote.deliveryFee, 0);
  assert.equal(promoFreeShip.quote.total, 40.0);

  const vipPlusStep10 = calculateTrustedOrderQuote({
    items: [{ price: 150, quantity: 1 }],
    zoneFee: 3.0,
    promoCode: 'STEP10',
  });
  assert.equal(vipPlusStep10.quote.discount, 30.0);
  assert.equal(vipPlusStep10.quote.deliveryFee, 0);
  assert.equal(vipPlusStep10.quote.total, 120.0);
});

test('prevents duplicate COD collection and blocks premature OTP verification before pickup', async () => {
  const store = createMemoryStore({
    'SSS-DUP-COD': {
      userId: 'cust-1',
      driverId: 'driver-1',
      status: 'Out for Delivery',
      paymentMethod: 'Cash On Delivery',
      paymentStatus: 'Unpaid',
      total: 55.0,
      codCollectedAmount: 55.0,
      codCollectedAt: '2026-12-28T00:00:00.000Z',
    },
    'SSS-NOT-PICKED': {
      userId: 'cust-1',
      driverId: 'driver-1',
      status: 'Driver Assigned',
      deliveryStatus: 'Driver Assigned',
      paymentMethod: 'Cash On Delivery',
      paymentStatus: 'Unpaid',
      total: 55.0,
    },
  });

  await handleGenerateDeliveryOtp({
    headers: { authorization: 'Bearer cust-jwt' },
    body: { orderId: 'SSS-DUP-COD' },
    verifyUser: fakeVerify,
    store,
    otpGenerator: () => '777888',
  });

  const dupCod = await handleVerifyDeliveryOtp({
    headers: { authorization: 'Bearer driver-jwt' },
    body: {
      orderId: 'SSS-DUP-COD',
      otp: '777888',
      codCollected: true,
      codCollectedAmount: 55.0,
    },
    verifyUser: fakeVerify,
    store,
  });
  assert.equal(dupCod.status, 409);

  await handleGenerateDeliveryOtp({
    headers: { authorization: 'Bearer cust-jwt' },
    body: { orderId: 'SSS-NOT-PICKED' },
    verifyUser: fakeVerify,
    store,
    otpGenerator: () => '654321',
  });

  const premature = await handleVerifyDeliveryOtp({
    headers: { authorization: 'Bearer driver-jwt' },
    body: {
      orderId: 'SSS-NOT-PICKED',
      otp: '654321',
      codCollected: true,
      codCollectedAmount: 55.0,
    },
    verifyUser: fakeVerify,
    store,
  });
  assert.equal(premature.status, 409);
});

test('locks OTP after 5 failed attempts (429) and supports Flutter otp/codCollectedAmount payload', async () => {
  const store = createMemoryStore({
    'SSS-LOCK': {
      userId: 'cust-1',
      driverId: 'driver-1',
      status: 'Out for Delivery',
      paymentMethod: 'Cash On Delivery',
      paymentStatus: 'Unpaid',
      total: 42.5,
    },
  });

  const gen = await handleGenerateDeliveryOtp({
    headers: { authorization: 'Bearer cust-jwt' },
    body: { orderId: 'SSS-LOCK' },
    verifyUser: fakeVerify,
    store,
    otpGenerator: () => '246810',
  });
  assert.equal(gen.status, 200);
  assert.equal(gen.body.otp, '246810');

  for (let i = 0; i < 5; i++) {
    const bad = await handleVerifyDeliveryOtp({
      headers: { authorization: 'Bearer driver-jwt' },
      body: {
        orderId: 'SSS-LOCK',
        otp: '000000',
        codCollected: true,
        codCollectedAmount: 42.5,
      },
      verifyUser: fakeVerify,
      store,
    });
    assert.equal(bad.status, 400);
  }

  // 6th attempt even with correct code MUST be locked (429)
  const locked = await handleVerifyDeliveryOtp({
    headers: { authorization: 'Bearer driver-jwt' },
    body: {
      orderId: 'SSS-LOCK',
      otp: '246810',
      codCollected: true,
      codCollectedAmount: 42.5,
    },
    verifyUser: fakeVerify,
    store,
  });
  assert.equal(locked.status, 429);

  // Customer regenerates fresh code -> succeeds using Flutter field names
  const regen = await handleGenerateDeliveryOtp({
    headers: { authorization: 'Bearer cust-jwt' },
    body: { orderId: 'SSS-LOCK' },
    verifyUser: fakeVerify,
    store,
    otpGenerator: () => '135790',
  });
  assert.equal(regen.status, 200);

  const ok = await handleVerifyDeliveryOtp({
    headers: { authorization: 'Bearer driver-jwt' },
    body: {
      orderId: 'SSS-LOCK',
      otp: '135790',
      codCollected: true,
      codCollectedAmount: 42.5,
    },
    verifyUser: fakeVerify,
    store,
  });
  assert.equal(ok.status, 200);
  assert.equal(ok.body.deliveryStatus, 'Delivered');
  assert.equal(ok.body.codCollectedAmount, 42.5);
});

test('rate limiter enforces per-IP sliding window and resets after expiry', () => {
  resetRateLimiter();
  const t0 = 1700000000000;
  for (let i = 0; i < 3; i++) {
    const r = checkRateLimit('1.2.3.4:/api/delivery-otp', { limit: 3, windowMs: 10_000, nowMs: t0 + i * 100 });
    assert.equal(r.allowed, true);
  }
  const blocked = checkRateLimit('1.2.3.4:/api/delivery-otp', { limit: 3, windowMs: 10_000, nowMs: t0 + 500 });
  assert.equal(blocked.allowed, false);
  assert.ok(blocked.retryAfterSec >= 1);

  const afterWindow = checkRateLimit('1.2.3.4:/api/delivery-otp', { limit: 3, windowMs: 10_000, nowMs: t0 + 11_000 });
  assert.equal(afterWindow.allowed, true);
});

test('parseServiceAccountConfig handles raw JSON, escaped newlines, base64 JSON, and rejects malformed input', () => {
  const sample = {
    project_id: 'smart-shoe-store-92523',
    client_email: 'firebase-adminsdk@smart-shoe-store-92523.iam.gserviceaccount.com',
    private_key: '-----BEGIN PRIVATE KEY-----\\nABC\\n-----END PRIVATE KEY-----\\n',
  };

  const fromRaw = parseServiceAccountConfig({
    FIREBASE_SERVICE_ACCOUNT_JSON: JSON.stringify(sample),
  });
  assert.equal(fromRaw.project_id, 'smart-shoe-store-92523');
  assert.ok(fromRaw.private_key.includes('\nABC\n'));

  const fromB64 = parseServiceAccountConfig({
    FIREBASE_SERVICE_ACCOUNT_JSON: Buffer.from(JSON.stringify(sample)).toString('base64'),
  });
  assert.equal(fromB64.client_email, sample.client_email);

  assert.throws(
    () => parseServiceAccountConfig({ FIREBASE_SERVICE_ACCOUNT_JSON: 'not-valid-json' }),
    /not valid JSON/
  );
  assert.throws(() => parseServiceAccountConfig({}), /not configured/);
});
