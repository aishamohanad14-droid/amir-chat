import {
  HttpException,
  ServiceUnavailableException,
  type ExecutionContext,
} from '@nestjs/common';
import { createHash } from 'node:crypto';
import { RedisService } from '../database/redis.service.js';
import { AuthRateLimitGuard } from './auth-rate-limit.guard.js';

describe('AuthRateLimitGuard', () => {
  function createContext() {
    const response = { setHeader: vi.fn() };
    const request = {
      ip: '192.0.2.10',
      method: 'POST',
      route: { path: '/login' },
      res: response,
    };
    const context = {
      switchToHttp: () => ({ getRequest: () => request }),
    } as ExecutionContext;
    return { context, response };
  }

  it('uses a hashed client address and allows attempts below the limit', async () => {
    const evalCommand = vi.fn().mockResolvedValue(1);
    const guard = new AuthRateLimitGuard({
      client: { eval: evalCommand },
    } as unknown as RedisService);
    const { context } = createContext();

    await expect(guard.canActivate(context)).resolves.toBe(true);

    expect(evalCommand).toHaveBeenCalledWith(
      expect.any(String),
      1,
      `security:auth:POST:/login:${createHash('sha256')
        .update('192.0.2.10')
        .digest('hex')}`,
      '900000',
    );
  });

  it('returns a retry interval when the attempt limit is exceeded', async () => {
    const guard = new AuthRateLimitGuard({
      client: { eval: vi.fn().mockResolvedValue(11) },
    } as unknown as RedisService);
    const { context, response } = createContext();

    const result = guard.canActivate(context);
    await expect(result).rejects.toBeInstanceOf(HttpException);
    await expect(result).rejects.toMatchObject({ status: 429 });
    expect(response.setHeader).toHaveBeenCalledWith('Retry-After', '900');
  });

  it('fails closed when the rate-limit store is unavailable', async () => {
    const guard = new AuthRateLimitGuard({
      client: {
        eval: vi.fn().mockRejectedValue(new Error('redis unavailable')),
      },
    } as unknown as RedisService);
    const { context } = createContext();

    await expect(guard.canActivate(context)).rejects.toBeInstanceOf(
      ServiceUnavailableException,
    );
  });
});
