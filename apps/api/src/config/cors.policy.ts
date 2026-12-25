import { parseCorsOrigins } from './environment.validation.js';

export function isOriginAllowed(
  origin: string | undefined,
  allowedOrigins: string[],
): boolean {
  if (!origin) {
    return true;
  }

  try {
    const parsed = new URL(origin);
    if (parsed.protocol !== 'http:' && parsed.protocol !== 'https:') {
      return false;
    }
    return allowedOrigins.includes(parsed.origin);
  } catch {
    return false;
  }
}

export function isConfiguredOriginAllowed(origin: string | undefined): boolean {
  const configured = process.env.CORS_ORIGINS?.trim();
  const allowedOrigins = configured
    ? parseCorsOrigins(configured)
    : ['http://localhost:3000', 'http://localhost:3002'];
  return isOriginAllowed(origin, allowedOrigins);
}

export function isTrustedLocalProxy(address: string): boolean {
  return (
    address === '127.0.0.1' ||
    address === '::1' ||
    address === '::ffff:127.0.0.1'
  );
}
