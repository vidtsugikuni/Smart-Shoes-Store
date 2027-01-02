import { cert, getApps, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore } from 'firebase-admin/firestore';

/**
 * Safely parses Firebase Admin service-account credentials from Vercel/Node env vars.
 * Supports:
 * - Raw JSON (multi-line or minified) in `FIREBASE_SERVICE_ACCOUNT_JSON`
 * - Base64-encoded JSON in `FIREBASE_SERVICE_ACCOUNT_JSON`
 * - Accidental surrounding single/double quotes and escaped `\\n` in `private_key`
 * - Split `FIREBASE_PROJECT_ID` + `FIREBASE_CLIENT_EMAIL` + `FIREBASE_PRIVATE_KEY`
 */
export function parseServiceAccountConfig(env = process.env) {
  const rawInput = (env.FIREBASE_SERVICE_ACCOUNT_JSON || '').trim();
  if (rawInput) {
    let candidate = rawInput;
    if (
      (candidate.startsWith("'") && candidate.endsWith("'")) ||
      (candidate.startsWith('"') && candidate.endsWith('"'))
    ) {
      candidate = candidate.slice(1, -1).trim();
    }

    if (!candidate.startsWith('{')) {
      try {
        const decoded = Buffer.from(candidate, 'base64').toString('utf8').trim();
        if (decoded.startsWith('{')) {
          candidate = decoded;
        }
      } catch {
        // Fall through to JSON.parse for clear error reporting.
      }
    }

    let parsed;
    try {
      parsed = JSON.parse(candidate);
    } catch {
      throw new Error(
        'FIREBASE_SERVICE_ACCOUNT_JSON is not valid JSON. Re-upload the full downloaded Firebase service-account .json file.'
      );
    }

    const projectId = (parsed.project_id || parsed.projectId || '').trim();
    const clientEmail = (parsed.client_email || parsed.clientEmail || '').trim();
    const rawKey = String(parsed.private_key || parsed.privateKey || '');
    const privateKey = rawKey.replace(/\\n/g, '\n').trim();

    if (!projectId || !clientEmail || !privateKey) {
      throw new Error(
        'FIREBASE_SERVICE_ACCOUNT_JSON is missing project_id, client_email, or private_key.'
      );
    }

    return {
      ...parsed,
      project_id: projectId,
      client_email: clientEmail,
      private_key: privateKey,
    };
  }

  const projectId = (env.FIREBASE_PROJECT_ID || '').trim();
  const clientEmail = (env.FIREBASE_CLIENT_EMAIL || '').trim();
  const privateKey = String(env.FIREBASE_PRIVATE_KEY || '')
    .replace(/\\n/g, '\n')
    .trim();

  if (projectId && clientEmail && privateKey) {
    return {
      project_id: projectId,
      client_email: clientEmail,
      private_key: privateKey,
    };
  }

  throw new Error(
    'Firebase Admin credentials not configured. Set FIREBASE_SERVICE_ACCOUNT_JSON in environment variables.'
  );
}

export function ensureFirebaseAdmin() {
  if (getApps().length > 0) return getApps()[0];
  const serviceAccount = parseServiceAccountConfig(process.env);
  return initializeApp({ credential: cert(serviceAccount) });
}

/**
 * Verifies a Firebase Auth ID token and loads the authoritative user role from Firestore `users/{uid}`.
 */
export async function verifyFirebaseUser(idToken) {
  const app = ensureFirebaseAdmin();
  const decoded = await getAuth(app).verifyIdToken(idToken, true);
  const userSnap = await getFirestore(app).collection('users').doc(decoded.uid).get();
  const data = userSnap.exists ? userSnap.data() : {};
  const role =
    data?.role === 'admin'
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
