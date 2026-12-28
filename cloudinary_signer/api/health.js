import { applyCorsHeaders } from '../lib/signer_core.js';

export default function handler(req, res) {
  applyCorsHeaders(req, res);
  if (req.method === 'OPTIONS') {
    return res.status(204).end();
  }
  const hasCloudName = Boolean((process.env.CLOUDINARY_CLOUD_NAME || '').trim());
  const hasApiKey = Boolean((process.env.CLOUDINARY_API_KEY || '').trim());
  const hasApiSecret = Boolean((process.env.CLOUDINARY_API_SECRET || '').trim());
  const hasCloudinary = hasCloudName && hasApiKey && hasApiSecret;
  const hasFirebase = Boolean(
    (process.env.FIREBASE_SERVICE_ACCOUNT_JSON || '').trim() ||
      ((process.env.FIREBASE_PROJECT_ID || '').trim() &&
        (process.env.FIREBASE_CLIENT_EMAIL || '').trim() &&
        (process.env.FIREBASE_PRIVATE_KEY || '').trim())
  );
  const missingEnvVars = [
    ...(!hasCloudName ? ['CLOUDINARY_CLOUD_NAME'] : []),
    ...(!hasApiKey ? ['CLOUDINARY_API_KEY'] : []),
    ...(!hasApiSecret ? ['CLOUDINARY_API_SECRET'] : []),
    ...(!hasFirebase ? ['FIREBASE_SERVICE_ACCOUNT_JSON'] : []),
  ];
  return res.status(200).json({
    ok: true,
    service: 'm3-shoes-cloudinary-signer',
    cloudinaryConfigured: hasCloudinary,
    firebaseAdminConfigured: hasFirebase,
    missingEnvVars,
  });
}
