import { cert, getApps, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore } from 'firebase-admin/firestore';

export function ensureFirebaseAdmin() {
  if (getApps().length > 0) return getApps()[0];

  const rawJson = process.env.FIREBASE_SERVICE_ACCOUNT_JSON;
  if (rawJson) {
    const serviceAccount = JSON.parse(rawJson);
    return initializeApp({ credential: cert(serviceAccount) });
  }

  const projectId = process.env.FIREBASE_PROJECT_ID;
  const clientEmail = process.env.FIREBASE_CLIENT_EMAIL;
  const privateKey = process.env.FIREBASE_PRIVATE_KEY?.replace(/\\n/g, '\n');

  if (projectId && clientEmail && privateKey) {
    return initializeApp({
      credential: cert({ projectId, clientEmail, privateKey }),
    });
  }

  throw new Error(
    'Firebase Admin credentials not configured. Set FIREBASE_SERVICE_ACCOUNT_JSON in environment variables.'
  );
}

/**
 * Verifies a Firebase Auth ID token and loads the authoritative user role from Firestore `users/{uid}`.
 */
export async function verifyFirebaseUser(idToken) {
  const app = ensureFirebaseAdmin();
  const decoded = await getAuth(app).verifyIdToken(idToken, true);
  const userSnap = await getFirestore(app).collection('users').doc(decoded.uid).get();
  const data = userSnap.exists ? userSnap.data() : {};
  const role = data?.role === 'admin'
    ? 'admin'
    : data?.role === 'driver'
      ? 'driver'
      : 'customer';
  return {
    uid: decoded.uid,
    email: decoded.email || data?.email || '',
    role,
  };
}
