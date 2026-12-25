import { createHash } from 'node:crypto';
import { UnauthorizedException, type ExecutionContext } from '@nestjs/common';
import { PrismaService } from '../database/prisma.service.js';
import { AuthGuard } from './auth.guard.js';

describe('AuthGuard', () => {
  const token = 'test-session-token';

  function createGuard(session: { userId: string } | null) {
    const prisma = {
      session: {
        findFirst: vi.fn().mockResolvedValue(session),
      },
      withUserContext: vi.fn(
        (_userId: string, operation: () => Promise<unknown>) => operation(),
      ),
      user: {
        findUnique: vi.fn().mockResolvedValue({ isBanned: false }),
      },
    };
    return {
      guard: new AuthGuard(prisma as unknown as PrismaService),
      prisma,
    };
  }

  it('hashes bearer tokens and attaches the session user to HTTP requests', async () => {
    const { guard, prisma } = createGuard({ userId: 'user-1' });
    const request: {
      headers: Record<string, string | undefined>;
      userId?: string;
    } = { headers: { authorization: `Bearer ${token}` } };
    const context = {
      getType: () => 'http',
      switchToHttp: () => ({ getRequest: () => request }),
    } as ExecutionContext;

    await expect(guard.canActivate(context)).resolves.toBe(true);

    expect(request.userId).toBe('user-1');
    expect(prisma.session.findFirst).toHaveBeenCalledWith(
      expect.objectContaining({
        where: expect.objectContaining({
          tokenHash: createHash('sha256').update(token).digest('hex'),
        }),
      }),
    );
  });

  it('rejects missing and expired session tokens', async () => {
    const { guard } = createGuard(null);
    const context = {
      getType: () => 'http',
      switchToHttp: () => ({
        getRequest: () => ({ headers: {} }),
      }),
    } as ExecutionContext;

    await expect(guard.canActivate(context)).rejects.toBeInstanceOf(
      UnauthorizedException,
    );
    await expect(guard.authenticateToken(token)).rejects.toBeInstanceOf(
      UnauthorizedException,
    );
  });

  it('rejects a session belonging to a platform-banned account', async () => {
    const prisma = {
      session: {
        findFirst: vi.fn().mockResolvedValue({ userId: 'banned-user' }),
      },
      withUserContext: vi.fn(
        (_userId: string, operation: () => Promise<unknown>) => operation(),
      ),
      user: {
        findUnique: vi.fn().mockResolvedValue({ isBanned: true }),
      },
    };
    const bannedGuard = new AuthGuard(prisma as unknown as PrismaService);

    await expect(bannedGuard.authenticateToken(token)).rejects.toBeInstanceOf(
      UnauthorizedException,
    );
  });
});
