/**
 * Lightweight in-memory sliding-window per-IP rate limiter for serverless/Node endpoints.
 */
const buckets = new Map();

export function getClientIp(req) {
  const xff = req.headers?.['x-forwarded-for'] || req.headers?.['X-Forwarded-For'];
  if (typeof xff === 'string' && xff.trim()) {
    return xff.split(',')[0].trim();
  }
  return req.socket?.remoteAddress || 'unknown';
}

export function checkRateLimit(
  key,
  { limit = 60, windowMs = 60_000, nowMs = Date.now() } = {}
) {
  const record = buckets.get(key) || { count: 0, resetAt: nowMs + windowMs };
  if (nowMs >= record.resetAt) {
    record.count = 0;
    record.resetAt = nowMs + windowMs;
  }
  record.count += 1;
  buckets.set(key, record);

  const remaining = Math.max(0, limit - record.count);
  const retryAfterSec = Math.max(1, Math.ceil((record.resetAt - nowMs) / 1000));
  return {
    allowed: record.count <= limit,
    remaining,
    retryAfterSec,
  };
}

export function resetRateLimiter() {
  buckets.clear();
}
