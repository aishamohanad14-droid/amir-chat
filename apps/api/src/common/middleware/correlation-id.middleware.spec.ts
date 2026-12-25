import { describe, expect, it } from 'vitest';
import {
  isValidCorrelationId,
  getCorrelationId,
} from './correlation-id.middleware.js';

describe('correlation ID', () => {
  it('accepts a bounded safe client ID', () => {
    expect(isValidCorrelationId('request-123_ABC')).toBe(true);
  });

  it('rejects unsafe or oversized IDs', () => {
    expect(isValidCorrelationId('bad value')).toBe(false);
    expect(isValidCorrelationId('x'.repeat(65))).toBe(false);
  });

  it('uses a valid supplied header', () => {
    const request = {
      headers: { 'x-correlation-id': 'qa-request-1' },
    };
    expect(getCorrelationId(request)).toBe('qa-request-1');
  });

  it('generates an ID for invalid supplied input', () => {
    const request = {
      headers: { 'x-correlation-id': 'invalid value\nwith-header-data' },
    };
    expect(isValidCorrelationId(getCorrelationId(request))).toBe(true);
  });
});
