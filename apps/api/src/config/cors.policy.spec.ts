import { afterEach, describe, expect, it, vi } from 'vitest';
import {
  isConfiguredOriginAllowed,
  isOriginAllowed,
  isTrustedLocalProxy,
} from './cors.policy.js';

describe('isOriginAllowed', () => {
  const allowed = ['http://localhost:3000', 'https://admin.example.com'];

  it('allows an exact origin', () => {
    expect(isOriginAllowed('http://localhost:3000', allowed)).toBe(true);
  });

  it('allows missing Origin for non-browser clients', () => {
    expect(isOriginAllowed(undefined, allowed)).toBe(true);
  });

  it('rejects a different origin', () => {
    expect(isOriginAllowed('https://evil.example.com', allowed)).toBe(false);
  });

  it('rejects invalid origins', () => {
    expect(isOriginAllowed('null', allowed)).toBe(false);
  });

  it('allows an explicitly configured Quick Tunnel origin, not sibling tunnels', () => {
    vi.stubEnv('CORS_ORIGINS', 'https://amir-api.trycloudflare.com');

    expect(
      isConfiguredOriginAllowed('https://amir-api.trycloudflare.com'),
    ).toBe(true);
    expect(isConfiguredOriginAllowed('https://other.trycloudflare.com')).toBe(
      false,
    );
  });

  it('trusts forwarded headers only from a loopback proxy peer', () => {
    expect(isTrustedLocalProxy('127.0.0.1')).toBe(true);
    expect(isTrustedLocalProxy('::1')).toBe(true);
    expect(isTrustedLocalProxy('::ffff:127.0.0.1')).toBe(true);
    expect(isTrustedLocalProxy('192.168.1.10')).toBe(false);
    expect(isTrustedLocalProxy('203.0.113.4')).toBe(false);
  });

  afterEach(() => {
    vi.unstubAllEnvs();
  });
});
