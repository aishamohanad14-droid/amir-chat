import { createHash, randomBytes, scryptSync } from 'node:crypto';
import { BadRequestException } from '@nestjs/common';
import { PrismaService } from '../database/prisma.service.js';
import { AuthService } from './auth.service.js';
import { GoogleIdTokenVerifier } from './google-id-token-verifier.js';

describe('AuthService.register', () => {
  it.each(['ali_2026', '@ali_2026'])(
    'normalizes the handle %s before saving it',
    async (submittedHandle) => {
      const user = {
        id: 'user-1',
        coinBalance: 1000,
        trialGranted: true,
        profile: {
          handle: '@ali_2026',
          displayName: 'Ali Ahmad',
          avatarUrl: null,
          bio: '',
        },
      };
      const prisma = {
        setCurrentUserId: vi.fn().mockResolvedValue(undefined),
        setGoogleSubject: vi.fn().mockResolvedValue(undefined),
        publicProfile: {
          findUnique: vi.fn().mockResolvedValue(null),
        },
        user: {
          create: vi.fn().mockResolvedValue({ id: user.id }),
          findUniqueOrThrow: vi.fn().mockResolvedValue(user),
        },
        session: { create: vi.fn().mockResolvedValue({}) },
      };
      const service = new AuthService(prisma as unknown as PrismaService);

      const result = await service.register({
        handle: submittedHandle,
        displayName: 'Ali Ahmad',
        password: 'Amir@2026',
      });

      expect(prisma.publicProfile.findUnique).toHaveBeenCalledWith(
        expect.objectContaining({ where: { handle: '@ali_2026' } }),
      );
      expect(prisma.user.create).toHaveBeenCalledWith(
        expect.objectContaining({
          data: expect.objectContaining({
            profile: {
              create: { handle: '@ali_2026', displayName: 'Ali Ahmad' },
            },
          }),
        }),
      );
      expect(result.user.handle).toBe('@ali_2026');
    },
  );

  it('rejects invalid handles before touching persistence', async () => {
    const findUnique = vi.fn();
    const service = new AuthService({
      publicProfile: { findUnique },
    } as unknown as PrismaService);

    await expect(
      service.register({
        handle: 'ali name',
        displayName: 'Ali Ahmad',
        password: 'Amir@2026',
      }),
    ).rejects.toBeInstanceOf(BadRequestException);
    expect(findUnique).not.toHaveBeenCalled();
  });
});

describe('AuthService.login trial grant', () => {
  it('grants the first-login balance only once under concurrent logins', async () => {
    const password = 'correct-horse-battery';
    const salt = randomBytes(16).toString('hex');
    let trialGrantCount = 0;
    const updateMany = vi.fn(async () => ({
      count: trialGrantCount++ === 0 ? 1 : 0,
    }));
    const createTransaction = vi.fn().mockResolvedValue({});
    const user = {
      id: 'user-1',
      passwordHash: `scrypt$${salt}$${scryptSync(password, salt, 64).toString('hex')}`,
      coinBalance: 0,
      trialGranted: false,
      profile: {
        handle: '@amir',
        displayName: 'Amir',
        avatarUrl: null,
        bio: '',
      },
    };
    const prisma = {
      setCurrentUserId: vi.fn().mockResolvedValue(undefined),
      publicProfile: {
        findUnique: vi.fn().mockResolvedValue({ id: user.id }),
      },
      user: {
        findUnique: vi.fn().mockResolvedValue(user),
        findUniqueOrThrow: vi.fn().mockResolvedValue(user),
      },
      session: { create: vi.fn().mockResolvedValue({}) },
      $transaction: vi.fn(
        async (
          callback: (tx: {
            user: { updateMany: typeof updateMany };
            coinTransaction: { create: typeof createTransaction };
          }) => Promise<unknown>,
        ) =>
          callback({
            user: { updateMany },
            coinTransaction: { create: createTransaction },
          }),
      ),
    };
    const service = new AuthService(prisma as unknown as PrismaService);

    await Promise.all([
      service.login({ handle: user.profile.handle, password }),
      service.login({ handle: user.profile.handle, password }),
    ]);

    expect(updateMany).toHaveBeenCalledTimes(2);
    expect(updateMany).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { id: user.id, trialGranted: false },
      }),
    );
    expect(createTransaction).toHaveBeenCalledTimes(1);
  });
});

describe('AuthService.googleLogin', () => {
  const identity = { subject: 'google-subject-1', displayName: 'Ali Ahmad' };

  it('creates an API account from a verified Google identity and a server session', async () => {
    const user = {
      id: 'user-google-1',
      coinBalance: 1000,
      trialGranted: true,
      profile: {
        handle: '@g_test',
        displayName: identity.displayName,
        avatarUrl: null,
        bio: '',
      },
    };
    const prisma = {
      setCurrentUserId: vi.fn().mockResolvedValue(undefined),
      setGoogleSubject: vi.fn().mockResolvedValue(undefined),
      user: {
        findUnique: vi.fn().mockResolvedValue(null),
        createMany: vi.fn().mockResolvedValue({ count: 1 }),
        findUniqueOrThrow: vi.fn().mockResolvedValue(user),
      },
      publicProfile: { create: vi.fn().mockResolvedValue({}) },
      coinTransaction: { create: vi.fn().mockResolvedValue({}) },
      session: { create: vi.fn().mockResolvedValue({}) },
    };
    const googleTokens = {
      verify: vi.fn().mockResolvedValue(identity),
    };
    const service = new AuthService(
      prisma as unknown as PrismaService,
      googleTokens as unknown as GoogleIdTokenVerifier,
    );

    const result = await service.googleLogin({ idToken: 'verified-id-token' });

    expect(googleTokens.verify).toHaveBeenCalledWith('verified-id-token');
    expect(prisma.setGoogleSubject).toHaveBeenCalledWith(identity.subject);
    expect(prisma.user.createMany).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({
          googleSubject: identity.subject,
          coinBalance: 1000,
          trialGranted: true,
        }),
        skipDuplicates: true,
      }),
    );
    expect(prisma.publicProfile.create).toHaveBeenCalledWith({
      data: expect.objectContaining({
        displayName: identity.displayName,
        handle: expect.stringMatching(/^@g_[a-f0-9]{24}$/),
      }),
    });
    expect(prisma.coinTransaction.create).toHaveBeenCalledWith({
      data: expect.objectContaining({
        userId: expect.stringMatching(/^user_[a-f0-9]{32}$/),
        amount: 1000,
        kind: 'WELCOME_TRIAL',
        reference: 'FIRST_ACCOUNT',
      }),
    });
    expect(result.user.id).toBe(user.id);
    expect(result.accessToken).toMatch(/^[a-f0-9]{64}$/);
    expect(result.refreshToken).toMatch(/^[a-f0-9]{64}$/);
  });

  it('reuses an existing account for the verified Google subject', async () => {
    const user = {
      id: 'user-google-1',
      isBanned: false,
      coinBalance: 1000,
      trialGranted: true,
      profile: {
        handle: '@g_existing',
        displayName: identity.displayName,
        avatarUrl: null,
        bio: '',
      },
    };
    const prisma = {
      setCurrentUserId: vi.fn().mockResolvedValue(undefined),
      setGoogleSubject: vi.fn().mockResolvedValue(undefined),
      user: {
        findUnique: vi.fn().mockResolvedValue(user),
        createMany: vi.fn(),
        findUniqueOrThrow: vi.fn().mockResolvedValue(user),
      },
      session: { create: vi.fn().mockResolvedValue({}) },
    };
    const googleTokens = { verify: vi.fn().mockResolvedValue(identity) };
    const service = new AuthService(
      prisma as unknown as PrismaService,
      googleTokens as unknown as GoogleIdTokenVerifier,
    );

    await service.googleLogin({ idToken: 'verified-id-token' });

    expect(prisma.user.findUnique).toHaveBeenCalledWith({
      where: { googleSubject: identity.subject },
      select: { id: true, isBanned: true },
    });
    expect(prisma.user.createMany).not.toHaveBeenCalled();
    expect(prisma.setCurrentUserId).toHaveBeenCalledWith(user.id);
    expect(prisma.setGoogleSubject).toHaveBeenCalledWith(identity.subject);
  });

  it('rejects a missing ID token before reading or creating accounts', async () => {
    const verify = vi.fn();
    const service = new AuthService(
      {} as PrismaService,
      { verify } as unknown as GoogleIdTokenVerifier,
    );

    await expect(service.googleLogin({})).rejects.toMatchObject({
      status: 401,
    });
    expect(verify).not.toHaveBeenCalled();
  });
});

describe('AuthService.refresh', () => {
  const refreshToken = 'a'.repeat(64);
  const refreshTokenHash = createHashForTest(refreshToken);
  const user = {
    id: 'user-1',
    coinBalance: 100,
    trialGranted: true,
    profile: {
      handle: '@amir',
      displayName: 'Amir',
      avatarUrl: null,
      bio: '',
    },
  };

  it('rotates both tokens and records the consumed refresh-token hash', async () => {
    const session = {
      id: 'session-1',
      userId: user.id,
      refreshExpiresAt: new Date(Date.now() + 60_000),
    };
    const transaction = {
      $queryRaw: vi.fn().mockResolvedValue([{ set_config: '' }]),
      session: {
        findFirst: vi.fn().mockResolvedValue(session),
        updateMany: vi.fn().mockResolvedValue({ count: 1 }),
      },
      rotatedRefreshToken: { create: vi.fn().mockResolvedValue({}) },
      user: { findUniqueOrThrow: vi.fn().mockResolvedValue(user) },
    };
    const prisma = {
      setCurrentUserId: vi.fn().mockResolvedValue(undefined),
      $transaction: vi.fn(
        (operation: (tx: typeof transaction) => Promise<unknown>) =>
          operation(transaction),
      ),
    };
    const service = new AuthService(prisma as unknown as PrismaService);

    const result = await service.refresh({ refreshToken });

    expect(result.token).toMatch(/^[a-f0-9]{64}$/);
    expect(result.accessToken).toBe(result.token);
    expect(result.refreshToken).toMatch(/^[a-f0-9]{64}$/);
    expect(result.refreshToken).not.toBe(refreshToken);
    expect(transaction.session.updateMany).toHaveBeenCalledWith(
      expect.objectContaining({
        where: expect.objectContaining({
          id: session.id,
          refreshTokenHash,
        }),
      }),
    );
    expect(transaction.rotatedRefreshToken.create).toHaveBeenCalledWith({
      data: {
        tokenHash: refreshTokenHash,
        userId: user.id,
        expiresAt: session.refreshExpiresAt,
      },
    });
  });

  it('revokes all of the user sessions when a rotated token is reused', async () => {
    const deleteMany = vi.fn().mockResolvedValue({ count: 2 });
    const transaction = {
      $queryRaw: vi.fn().mockResolvedValue([{ set_config: '' }]),
      session: {
        findFirst: vi.fn().mockResolvedValue(null),
        deleteMany,
      },
      rotatedRefreshToken: {
        findFirst: vi.fn().mockResolvedValue({ userId: user.id }),
      },
    };
    const prisma = {
      setCurrentUserId: vi.fn().mockResolvedValue(undefined),
      $transaction: vi.fn(
        (operation: (tx: typeof transaction) => Promise<unknown>) =>
          operation(transaction),
      ),
    };
    const service = new AuthService(prisma as unknown as PrismaService);

    await expect(service.refresh({ refreshToken })).rejects.toMatchObject({
      status: 401,
    });
    expect(deleteMany).toHaveBeenCalledWith({ where: { userId: user.id } });
  });

  it('revokes sessions when concurrent refreshes race to rotate one token', async () => {
    const deleteMany = vi.fn().mockResolvedValue({ count: 2 });
    const transaction = {
      $queryRaw: vi.fn().mockResolvedValue([{ set_config: '' }]),
      session: {
        findFirst: vi.fn().mockResolvedValue({
          id: 'session-1',
          userId: user.id,
          refreshExpiresAt: new Date(Date.now() + 60_000),
        }),
        updateMany: vi.fn().mockResolvedValue({ count: 0 }),
        deleteMany,
      },
      rotatedRefreshToken: { create: vi.fn() },
    };
    const prisma = {
      setCurrentUserId: vi.fn().mockResolvedValue(undefined),
      $transaction: vi.fn(
        (operation: (tx: typeof transaction) => Promise<unknown>) =>
          operation(transaction),
      ),
    };
    const service = new AuthService(prisma as unknown as PrismaService);

    await expect(service.refresh({ refreshToken })).rejects.toMatchObject({
      status: 401,
    });
    expect(deleteMany).toHaveBeenCalledWith({ where: { userId: user.id } });
    expect(transaction.rotatedRefreshToken.create).not.toHaveBeenCalled();
  });

  it('rejects malformed refresh tokens before querying persistence', async () => {
    const transaction = vi.fn();
    const service = new AuthService({
      $transaction: transaction,
    } as unknown as PrismaService);

    await expect(
      service.refresh({ refreshToken: 'invalid' }),
    ).rejects.toMatchObject({
      status: 401,
    });
    expect(transaction).not.toHaveBeenCalled();
  });
});

function createHashForTest(value: string): string {
  return createHash('sha256').update(value).digest('hex');
}
