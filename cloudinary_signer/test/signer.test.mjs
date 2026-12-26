import assert from 'node:assert/strict';
import test from 'node:test';
import {
  MAX_FILE_SIZE_BYTES,
  computeCloudinarySignature,
  handleDeleteRequest,
  handleSignRequest,
  resolveCorsOrigin,
} from '../lib/signer_core.js';

const FAKE_ENV = {
  CLOUDINARY_CLOUD_NAME: 'demo-cloud',
  CLOUDINARY_API_KEY: '1234567890',
  CLOUDINARY_API_SECRET: 'super-secret-never-in-flutter',
};

const fakeVerify = async (token) => {
  if (token === 'admin-token') return { uid: 'admin-1', role: 'admin' };
  if (token === 'cust-token') return { uid: 'cust-1', role: 'customer' };
  throw new Error('Expired or invalid token');
};

test('rejects unauthenticated upload signature requests with 401', async () => {
  const res = await handleSignRequest({
    headers: {},
    body: { target: 'product', entityId: 'shoe-1' },
    verifyUser: fakeVerify,
    env: FAKE_ENV,
  });
  assert.equal(res.status, 401);
});

test('blocks customers from signing product or category image uploads (403)', async () => {
  for (const target of ['product', 'category']) {
    const res = await handleSignRequest({
      headers: { authorization: 'Bearer cust-token' },
      body: { target, entityId: 'item-1' },
      verifyUser: fakeVerify,
      env: FAKE_ENV,
    });
    assert.equal(res.status, 403);
  }
});

test('allows admin to sign product and category image uploads with valid SHA-1 signature', async () => {
  const res = await handleSignRequest({
    headers: { authorization: 'Bearer admin-token' },
    body: { target: 'product', entityId: 'shoe-42' },
    verifyUser: fakeVerify,
    env: FAKE_ENV,
    nowSeconds: () => 1700000000,
  });
  assert.equal(res.status, 200);
  assert.equal(res.body.cloudName, 'demo-cloud');
  assert.equal(res.body.folder, 'm3_shoes_store/products/shoe-42');
  assert.equal(res.body.allowedFormats, 'jpg,jpeg,png,webp');

  const expectedSig = computeCloudinarySignature(
    {
      allowed_formats: 'jpg,jpeg,png,webp',
      folder: res.body.folder,
      public_id: res.body.publicId,
      timestamp: 1700000000,
    },
    FAKE_ENV.CLOUDINARY_API_SECRET
  );
  assert.equal(res.body.signature, expectedSig);
  assert.equal('apiSecret' in res.body, false);
});

test('allows customer to sign own profile photo but blocks other users', async () => {
  const own = await handleSignRequest({
    headers: { authorization: 'Bearer cust-token' },
    body: { target: 'profile', entityId: 'cust-1' },
    verifyUser: fakeVerify,
    env: FAKE_ENV,
  });
  assert.equal(own.status, 200);
  assert.equal(own.body.folder, 'm3_shoes_store/users/cust-1/profile');

  const other = await handleSignRequest({
    headers: { authorization: 'Bearer cust-token' },
    body: { target: 'profile', entityId: 'cust-2' },
    verifyUser: fakeVerify,
    env: FAKE_ENV,
  });
  assert.equal(other.status, 403);
});

test('rejects path traversal entityId values with 400', async () => {
  const res = await handleSignRequest({
    headers: { authorization: 'Bearer admin-token' },
    body: { target: 'product', entityId: '../secrets' },
    verifyUser: fakeVerify,
    env: FAKE_ENV,
  });
  assert.equal(res.status, 400);
});

test('allows admin signed delete and blocks customers or mismatched publicId folders', async () => {
  let calledUrl = '';
  const mockFetch = async (url) => {
    calledUrl = url;
    return { ok: true, json: async () => ({ result: 'ok' }) };
  };

  // Customer cannot delete product image
  const custDel = await handleDeleteRequest({
    headers: { authorization: 'Bearer cust-token' },
    body: {
      target: 'product',
      entityId: 'shoe-42',
      publicId: 'm3_shoes_store/products/shoe-42/img1',
    },
    verifyUser: fakeVerify,
    env: FAKE_ENV,
    fetchImpl: mockFetch,
  });
  assert.equal(custDel.status, 403);

  // Admin cannot delete publicId outside target folder
  const badPath = await handleDeleteRequest({
    headers: { authorization: 'Bearer admin-token' },
    body: {
      target: 'product',
      entityId: 'shoe-42',
      publicId: 'm3_shoes_store/products/other-shoe/img1',
    },
    verifyUser: fakeVerify,
    env: FAKE_ENV,
    fetchImpl: mockFetch,
  });
  assert.equal(badPath.status, 403);

  // Admin deletes matching product image
  const okDel = await handleDeleteRequest({
    headers: { authorization: 'Bearer admin-token' },
    body: {
      target: 'product',
      entityId: 'shoe-42',
      publicId: 'm3_shoes_store/products/shoe-42/img1',
    },
    verifyUser: fakeVerify,
    env: FAKE_ENV,
    fetchImpl: mockFetch,
    nowSeconds: () => 1700000100,
  });
  assert.equal(okDel.status, 200);
  assert.equal(okDel.body.deleted, true);
  assert.equal(calledUrl, 'https://api.cloudinary.com/v1_1/demo-cloud/image/destroy');
});

test('enforces server-side 5 MB max file size on sign requests (400)', async () => {
  const res = await handleSignRequest({
    headers: { authorization: 'Bearer admin-token' },
    body: {
      target: 'product',
      entityId: 'shoe-42',
      fileSize: MAX_FILE_SIZE_BYTES + 1,
      mimeType: 'image/jpeg',
    },
    verifyUser: fakeVerify,
    env: FAKE_ENV,
  });
  assert.equal(res.status, 400);
  assert.match(res.body.error, /5 MB/);
});

test('enforces server-side allowed image MIME types on sign requests (400)', async () => {
  const res = await handleSignRequest({
    headers: { authorization: 'Bearer admin-token' },
    body: {
      target: 'product',
      entityId: 'shoe-42',
      fileSize: 2048,
      mimeType: 'application/pdf',
    },
    verifyUser: fakeVerify,
    env: FAKE_ENV,
  });
  assert.equal(res.status, 400);
  assert.match(res.body.error, /Unsupported image format/);
});

test('CORS policy allows storefront domain, localhost dev, and native clients while blocking untrusted origins', () => {
  assert.equal(resolveCorsOrigin(undefined), null);
  assert.equal(
    resolveCorsOrigin('https://smart-shoe-store-92523.web.app'),
    'https://smart-shoe-store-92523.web.app'
  );
  assert.equal(resolveCorsOrigin('http://localhost:54321'), 'http://localhost:54321');
  assert.equal(resolveCorsOrigin('https://evil-phishing-site.example'), false);
  assert.equal(
    resolveCorsOrigin('https://custom.example.com', {
      ALLOWED_ORIGINS: 'https://custom.example.com',
    }),
    'https://custom.example.com'
  );
});
