import { applyCorsHeaders } from '../lib/signer_core.js';

export default function handler(req, res) {
  applyCorsHeaders(req, res);
  if (req.method === 'OPTIONS') {
    return res.status(204).end();
  }
  const hasCloudinary = Boolean(
    process.env.CLOUDINARY_CLOUD_NAME &&
      process.env.CLOUDINARY_API_KEY &&
      process.env.CLOUDINARY_API_SECRET
  );
  const hasFirebase = Boolean(
    process.env.FIREBASE_SERVICE_ACCOUNT_JSON ||
      (process.env.FIREBASE_PROJECT_ID &&
        process.env.FIREBASE_CLIENT_EMAIL &&
        process.env.FIREBASE_PRIVATE_KEY)
  );
  return res.status(200).json({
    ok: true,
    service: 'm3-shoes-cloudinary-signer',
    cloudinaryConfigured: hasCloudinary,
    firebaseAdminConfigured: hasFirebase,
  });
}
