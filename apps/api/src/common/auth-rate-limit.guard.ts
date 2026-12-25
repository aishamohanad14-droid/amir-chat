import {
  CanActivate,
  ExecutionContext,
  HttpException,
  HttpStatus,
  Injectable,
  ServiceUnavailableException,
} from '@nestjs/common';
import { createHash } from 'node:crypto';
import { RedisService } from '../database/redis.service.js';

const WINDOW_MS = 15 * 60 * 1000;
const MAX_ATTEMPTS = 10;
const INCREMENT_WITH_TTL = `
local count = redis.call('INCR', KEYS[1])
if count == 1 then
  redis.call('PEXPIRE', KEYS[1], ARGV[1])
end
return count
`;

interface AuthRequest {
  ip?: string;
  method?: string;
  route?: { path?: string };
  socket?: { remoteAddress?: string };
  res?: { setHeader(name: string, value: string): void };
}

@Injectable()
export class AuthRateLimitGuard implements CanActivate {
  constructor(private readonly redis: RedisService) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const request = context.switchToHttp().getRequest<AuthRequest>();
    const address = request.ip?.trim() || request.socket?.remoteAddress?.trim();
    if (!address) {
      throw new ServiceUnavailableException(
        'Authentication is temporarily unavailable',
      );
    }

    const route = request.route?.path ?? 'auth';
    const addressHash = createHash('sha256').update(address).digest('hex');
    const key = `security:auth:${request.method ?? 'POST'}:${route}:${addressHash}`;

    try {
      const count = await this.redis.client.eval(
        INCREMENT_WITH_TTL,
        1,
        key,
        String(WINDOW_MS),
      );
      if (typeof count !== 'number' || !Number.isSafeInteger(count)) {
        throw new Error('Rate-limit store returned an invalid counter');
      }
      if (count > MAX_ATTEMPTS) {
        request.res?.setHeader('Retry-After', String(WINDOW_MS / 1000));
        throw new HttpException(
          'Too many authentication attempts; try again later',
          HttpStatus.TOO_MANY_REQUESTS,
        );
      }
      return true;
    } catch (error) {
      if (
        error instanceof HttpException &&
        error.getStatus() === HttpStatus.TOO_MANY_REQUESTS
      ) {
        throw error;
      }
      throw new ServiceUnavailableException(
        'Authentication is temporarily unavailable',
      );
    }
  }
}
