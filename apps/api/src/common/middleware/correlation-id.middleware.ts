import { randomUUID } from 'node:crypto';
import { NextFunction, Request, Response } from 'express';

export const CORRELATION_ID_HEADER = 'x-correlation-id';
const MAX_CORRELATION_ID_LENGTH = 64;
const CORRELATION_ID_PATTERN = /^[A-Za-z0-9][A-Za-z0-9._:-]{0,63}$/;

export function getCorrelationId(request: Pick<Request, 'headers'>): string {
  const value = request.headers[CORRELATION_ID_HEADER];
  if (typeof value === 'string' && isValidCorrelationId(value)) {
    return value;
  }
  return randomUUID();
}

export function isValidCorrelationId(value: string): boolean {
  return (
    value.length <= MAX_CORRELATION_ID_LENGTH &&
    CORRELATION_ID_PATTERN.test(value)
  );
}

export function correlationIdMiddleware(
  request: Request,
  response: Response,
  next: NextFunction,
) {
  const correlationId = getCorrelationId(request);
  request.correlationId = correlationId;
  response.setHeader(CORRELATION_ID_HEADER, correlationId);
  next();
}

declare global {
  namespace Express {
    interface Request {
      correlationId?: string;
    }
  }
}
