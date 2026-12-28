import crypto from 'node:crypto';

export const ALLOWED_FORMATS = 'jpg,jpeg,png,webp';
export const ALLOWED_MIME_TYPES = new Set([
  'image/jpeg',
  'image/jpg',
  'image/png',
  'image/webp',
]);
export const MAX_FILE_SIZE_BYTES = 5 * 1024 * 1024; // 5 MB
export const ROOT_FOLDER = 'm3_shoes_store';
const SAFE_ID_RE = /^[a-zA-Z0-9_-]{1,64}$/;
const LOCALHOST_RE = /^https?:\/\/(localhost|127\.0\.0\.1)(:\d{1,5})?$/i;

const DEFAULT_ALLOWED_ORIGINS = [
  'https://smart-shoe-store-92523.web.app',
  'https://smart-shoe-store-92523.firebaseapp.com',
];

/**
 * Resolves the CORS Allow-Origin header for Flutter Web production + local dev.
 * Native mobile clients (Android/iOS) omit Origin and are permitted normally.
 */
export function resolveCorsOrigin(requestOrigin, env = process.env) {
  if (!requestOrigin) return null;
  const origin = String(requestOrigin).trim();
  if (LOCALHOST_RE.test(origin)) return origin;

  const extra = (env.ALLOWED_ORIGINS || '')
    .split(',')
    .map((s) => s.trim())
    .filter(Boolean);
  const allowed = new Set([...DEFAULT_ALLOWED_ORIGINS, ...extra]);
  return allowed.has(origin) ? origin : false;
}

export function applyCorsHeaders(req, res, env = process.env) {
  const origin = req.headers?.origin || req.headers?.Origin;
  const resolved = resolveCorsOrigin(origin, env);
  res.setHeader('Vary', 'Origin');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization');
  if (typeof resolved === 'string') {
    res.setHeader('Access-Control-Allow-Origin', resolved);
  }
  return resolved !== false;
}

/**
 * Computes Cloudinary's official SHA-1 API signature over sorted non-empty parameters.
 */
export function computeCloudinarySignature(params, apiSecret) {
  const toSign = Object.keys(params)
    .filter((k) => params[k] !== undefined && params[k] !== null && params[k] !== '')
    .sort()
    .map((k) => `${k}=${params[k]}`)
    .join('&');
  return crypto.createHash('sha1').update(`${toSign}${apiSecret}`).digest('hex');
}

/**
 * Enforces server-side file size (<= 5 MB) and MIME/format rules beyond client checks.
 */
export function validateUploadMetadata(body = {}) {
  if (body.fileSize !== undefined && body.fileSize !== null) {
    const size = Number(body.fileSize);
    if (!Number.isFinite(size) || size <= 0) {
      return { ok: false, status: 400, error: 'Invalid fileSize: file appears empty.' };
    }
    if (size > MAX_FILE_SIZE_BYTES) {
      return {
        ok: false,
        status: 400,
        error: 'Image exceeds the 5 MB server-side size limit.',
      };
    }
  }

  if (body.mimeType !== undefined && body.mimeType !== null && String(body.mimeType).trim() !== '') {
    const mime = String(body.mimeType).trim().toLowerCase();
    if (!ALLOWED_MIME_TYPES.has(mime)) {
      return {
        ok: false,
        status: 400,
        error: 'Unsupported image format. Only JPG, JPEG, PNG, and WebP are permitted.',
      };
    }
  }

  return { ok: true };
}

/**
 * Enforces server-side RBAC:
 * - product / category images: admin role ONLY
 * - profile images: owner (entityId === uid) or admin ONLY
 */
export function authorizeMediaAction({ user, target, entityId, publicId = null }) {
  if (!user || !user.uid) {
    return { ok: false, status: 401, error: 'Authentication required.' };
  }

  const normalizedTarget = String(target || '').trim().toLowerCase();
  const normalizedEntity = String(entityId || '').trim();
  if (!SAFE_ID_RE.test(normalizedEntity)) {
    return {
      ok: false,
      status: 400,
      error: 'Invalid entityId. Only letters, numbers, dashes, and underscores are allowed.',
    };
  }

  const isAdmin = user.role === 'admin';
  let folder;

  if (normalizedTarget === 'product') {
    if (!isAdmin) {
      return { ok: false, status: 403, error: 'Forbidden: Admin role required for product images.' };
    }
    folder = `${ROOT_FOLDER}/products/${normalizedEntity}`;
  } else if (normalizedTarget === 'category') {
    if (!isAdmin) {
      return { ok: false, status: 403, error: 'Forbidden: Admin role required for category images.' };
    }
    folder = `${ROOT_FOLDER}/categories/${normalizedEntity}`;
  } else if (normalizedTarget === 'profile') {
    if (!isAdmin && normalizedEntity !== user.uid) {
      return {
        ok: false,
        status: 403,
        error: 'Forbidden: Customers can only manage their own profile image.',
      };
    }
    folder = `${ROOT_FOLDER}/users/${normalizedEntity}/profile`;
  } else {
    return {
      ok: false,
      status: 400,
      error: 'Invalid target. Must be product, category, or profile.',
    };
  }

  if (publicId !== null) {
    const cleanPublicId = String(publicId || '').trim();
    if (!cleanPublicId || !cleanPublicId.startsWith(`${folder}/`) || cleanPublicId.includes('..')) {
      return {
        ok: false,
        status: 403,
        error: 'Forbidden: publicId does not match the authorized resource folder.',
      };
    }
  }

  return { ok: true, folder, target: normalizedTarget, entityId: normalizedEntity };
}

export function extractBearerToken(headers = {}) {
  const raw = headers.authorization || headers.Authorization || '';
  if (typeof raw !== 'string' || !raw.startsWith('Bearer ')) return null;
  const token = raw.slice(7).trim();
  return token.length > 0 ? token : null;
}

/**
 * Generates signed Cloudinary upload parameters after verifying Firebase Auth,
 * server-side role permissions, and image size/format constraints.
 */
export async function handleSignRequest({
  headers,
  body,
  verifyUser,
  env = process.env,
  nowSeconds = () => Math.floor(Date.now() / 1000),
}) {
  const token = extractBearerToken(headers);
  if (!token) {
    return { status: 401, body: { error: 'Missing Authorization Bearer token.' } };
  }

  const cloudName = (env.CLOUDINARY_CLOUD_NAME || '').trim();
  const apiKey = (env.CLOUDINARY_API_KEY || '').trim();
  const apiSecret = (env.CLOUDINARY_API_SECRET || '').trim();
  if (!cloudName || !apiKey || !apiSecret) {
    return {
      status: 500,
      body: { error: 'Server misconfiguration: Cloudinary environment variables are missing.' },
    };
  }

  let user;
  try {
    user = await verifyUser(token);
  } catch (err) {
    return { status: 401, body: { error: `Invalid Firebase token: ${err.message}` } };
  }

  const metaCheck = validateUploadMetadata(body);
  if (!metaCheck.ok) {
    return { status: metaCheck.status, body: { error: metaCheck.error } };
  }

  const authz = authorizeMediaAction({
    user,
    target: body?.target,
    entityId: body?.entityId,
  });
  if (!authz.ok) {
    return { status: authz.status, body: { error: authz.error } };
  }

  const timestamp = nowSeconds();
  const assetId = crypto.randomUUID().replace(/-/g, '').slice(0, 16);
  const publicId = assetId;
  const signable = {
    allowed_formats: ALLOWED_FORMATS,
    folder: authz.folder,
    public_id: publicId,
    timestamp,
  };
  const signature = computeCloudinarySignature(signable, apiSecret);

  return {
    status: 200,
    body: {
      cloudName,
      apiKey,
      timestamp,
      folder: authz.folder,
      publicId,
      allowedFormats: ALLOWED_FORMATS,
      signature,
      uploadUrl: `https://api.cloudinary.com/v1_1/${cloudName}/image/upload`,
    },
  };
}

/**
 * Deletes a Cloudinary asset via signed Admin Destroy API after verifying Firebase Auth + role.
 */
export async function handleDeleteRequest({
  headers,
  body,
  verifyUser,
  env = process.env,
  fetchImpl = fetch,
  nowSeconds = () => Math.floor(Date.now() / 1000),
}) {
  const token = extractBearerToken(headers);
  if (!token) {
    return { status: 401, body: { error: 'Missing Authorization Bearer token.' } };
  }

  const cloudName = (env.CLOUDINARY_CLOUD_NAME || '').trim();
  const apiKey = (env.CLOUDINARY_API_KEY || '').trim();
  const apiSecret = (env.CLOUDINARY_API_SECRET || '').trim();
  if (!cloudName || !apiKey || !apiSecret) {
    return {
      status: 500,
      body: { error: 'Server misconfiguration: Cloudinary environment variables are missing.' },
    };
  }

  let user;
  try {
    user = await verifyUser(token);
  } catch (err) {
    return { status: 401, body: { error: `Invalid Firebase token: ${err.message}` } };
  }

  const publicId = String(body?.publicId || '').trim();
  const authz = authorizeMediaAction({
    user,
    target: body?.target,
    entityId: body?.entityId,
    publicId,
  });
  if (!authz.ok) {
    return { status: authz.status, body: { error: authz.error } };
  }

  const timestamp = nowSeconds();
  const signature = computeCloudinarySignature(
    { invalidate: 'true', public_id: publicId, timestamp },
    apiSecret
  );

  const form = new URLSearchParams({
    public_id: publicId,
    timestamp: String(timestamp),
    invalidate: 'true',
    api_key: apiKey,
    signature,
  });

  const resp = await fetchImpl(
    `https://api.cloudinary.com/v1_1/${cloudName}/image/destroy`,
    {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: form.toString(),
    }
  );
  const payload = await resp.json().catch(() => ({}));
  if (!resp.ok) {
    return {
      status: 502,
      body: { error: payload?.error?.message || 'Cloudinary delete failed.' },
    };
  }

  return {
    status: 200,
    body: {
      deleted: payload.result === 'ok' || payload.result === 'not found',
      result: payload.result || 'unknown',
      publicId,
    },
  };
}
