# M3 Shoes Store — Secure Cloudinary Signer Backend (100% Free, No Credit Card)

This lightweight Node.js backend keeps your **Cloudinary API Secret** off the Flutter client and enforces **server-side Firebase Authentication + Firestore Role Verification** for every image upload and deletion.

## Why This Backend Exists
- **Zero Secrets in Flutter:** `CLOUDINARY_API_SECRET` lives only in backend environment variables.
- **No Unsigned Admin Uploads:** Every product, category, and profile upload receives a short-lived SHA-1 signature only after verifying the caller's Firebase ID token and Firestore `users/{uid}.role`.
- **RBAC Rules Enforced Server-Side:**
  - `product` & `category` uploads/deletions → **`role == 'admin'` ONLY**
  - `profile` uploads/deletions → **Owner (`entityId == uid`) or Admin ONLY**
- **100% Free Hosting (No Credit Card Required):** Deploy in 2 minutes to **Vercel Hobby Free** (recommended) or **Render Free**.

## Option 1: Deploy Free on Vercel Hobby (Recommended — No Credit Card)
1. Push this repository to GitHub (`vidtsugikuni/Smart-Shoes-Store`).
2. Sign in to [vercel.com](https://vercel.com) with your GitHub account (choose **Hobby — Free**).
3. Click **Add New → Project**, select `Smart-Shoes-Store`, and set **Root Directory** to `cloudinary_signer`.
4. Add these Environment Variables in Vercel:
   - `CLOUDINARY_CLOUD_NAME` = your Cloudinary Cloud Name (from Cloudinary Dashboard)
   - `CLOUDINARY_API_KEY` = your Cloudinary API Key
   - `CLOUDINARY_API_SECRET` = your Cloudinary API Secret
   - `FIREBASE_SERVICE_ACCOUNT_JSON` = single-line JSON from **Firebase Console → Project Settings → Service accounts → Generate new private key**
5. Click **Deploy**. Copy your free HTTPS URL (e.g. `https://m3-shoes-signer.vercel.app`).

## Option 2: Run Locally for Development
```bash
cd cloudinary_signer
npm install
export CLOUDINARY_CLOUD_NAME="YOUR_CLOUD_NAME"
export CLOUDINARY_API_KEY="your_api_key"
export CLOUDINARY_API_SECRET="your_api_secret"
export FIREBASE_SERVICE_ACCOUNT_JSON='{"type":"service_account",...}'
npm start
# Runs on http://localhost:8787
```

## Connect Flutter to Your Signer Backend
Run Flutter with `--dart-define` (or update `lib/config/cloudinary_config.dart` with your public Cloud Name and public HTTPS signer URL — never put API secrets in Flutter):
```bash
flutter run -d chrome \
  --dart-define=CLOUDINARY_CLOUD_NAME=your_cloud_name \
  --dart-define=CLOUDINARY_SIGNER_URL=https://m3-shoes-signer.vercel.app
```

## Run Backend Security Tests
```bash
cd cloudinary_signer
node --test test/signer.test.mjs
```
