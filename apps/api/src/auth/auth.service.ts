import {
  BadRequestException,
  ConflictException,
  Injectable,
  Inject,
  UnauthorizedException,
} from '@nestjs/common';
import {
  createHash,
  randomBytes,
  scryptSync,
  timingSafeEqual,
} from 'node:crypto';
import { PrismaService } from '../database/prisma.service.js';
import { AUTH_HANDLE_PATTERN, normalizeAuthHandle } from './auth.validation.js';
import { GoogleIdTokenVerifier } from './google-id-token-verifier.js';

const ACCESS_TOKEN_TTL_MS = 15 * 60 * 1000;
const REFRESH_TOKEN_TTL_MS = 30 * 24 * 60 * 60 * 1000;

@Injectable()
export class AuthService {
  constructor(
    private readonly prisma: PrismaService,
    @Inject(GoogleIdTokenVerifier)
    private readonly googleTokens = new GoogleIdTokenVerifier(),
  ) {}

  async register(input: {
    handle?: string;
    displayName?: string;
    password?: string;
  }) {
    const handle = normalizeAuthHandle(input.handle);
    if (typeof handle !== 'string' || !AUTH_HANDLE_PATTERN.test(handle)) {
      throw new BadRequestException(
        'Handle must contain 2 to 30 letters, numbers, underscores, periods, or hyphens.',
      );
    }
    if (
      typeof input.displayName !== 'string' ||
      input.displayName.trim().length < 2
    ) {
      throw new UnauthorizedException('Display name is too short');
    }
    if (typeof input.password !== 'string' || input.password.length < 8) {
      throw new UnauthorizedException('Password must be at least 8 characters');
    }
    const existing = await this.prisma.publicProfile.findUnique({
      where: { handle },
      select: { id: true },
    });
    if (existing) {
      throw new ConflictException('Handle is already taken');
    }
    const userId = `user_${randomBytes(16).toString('hex')}`;
    await this.prisma.setCurrentUserId(userId);
    const user = await this.prisma.user.create({
      data: {
        id: userId,
        passwordHash: this.hashPassword(input.password),
        coinBalance: 1000,
        trialGranted: true,
        profile: {
          create: {
            handle,
            displayName: input.displayName.trim(),
          },
        },
        coinTransactions: {
          create: {
            amount: 1000,
            kind: 'WELCOME_TRIAL',
            reference: 'FIRST_ACCOUNT',
          },
        },
      },
    });
    return this.createSession(user.id);
  }

  async login(input: { handle?: string; password?: string }) {
    if (
      typeof input.handle !== 'string' ||
      typeof input.password !== 'string' ||
      input.password.length < 8
    ) {
      throw new UnauthorizedException('Invalid handle or password');
    }
    const profile = await this.prisma.publicProfile.findUnique({
      where: { handle: input.handle.trim() },
      select: { id: true },
    });
    if (profile) await this.prisma.setCurrentUserId(profile.id);
    const user = profile
      ? await this.prisma.user.findUnique({
          where: { id: profile.id },
          select: {
            id: true,
            passwordHash: true,
            trialGranted: true,
            isBanned: true,
          },
        })
      : null;
    if (
      !user ||
      user.isBanned ||
      !this.verifyPassword(input.password, user.passwordHash)
    ) {
      throw new UnauthorizedException('Invalid handle or password');
    }
    if (!user.trialGranted) {
      await this.prisma.$transaction(async (tx) => {
        const grant = await tx.user.updateMany({
          where: { id: user.id, trialGranted: false },
          data: { coinBalance: { increment: 1000 }, trialGranted: true },
        });
        if (grant.count !== 1) return;
        await tx.coinTransaction.create({
          data: {
            userId: user.id,
            amount: 1000,
            kind: 'WELCOME_TRIAL',
            reference: `FIRST_LOGIN:${user.id}`,
          },
        });
      });
    }
    return this.createSession(user.id);
  }

  async googleLogin(input: { idToken?: string }) {
    if (typeof input.idToken !== 'string') {
      throw new UnauthorizedException('Invalid Google ID token');
    }
    const identity = await this.googleTokens.verify(input.idToken);
    await this.prisma.setGoogleSubject(identity.subject);
    const existingUser = await this.prisma.user.findUnique({
      where: { googleSubject: identity.subject },
      select: { id: true, isBanned: true },
    });

    if (existingUser) {
      if (existingUser.isBanned) {
        throw new UnauthorizedException('Invalid Google account');
      }
      await this.prisma.setCurrentUserId(existingUser.id);
      return this.createSession(existingUser.id);
    }

    const userId = `user_${randomBytes(16).toString('hex')}`;
    const handle = `@g_${createHash('sha256')
      .update(identity.subject)
      .digest('hex')
      .slice(0, 24)}`;
    const created = await this.prisma.user.createMany({
      data: {
        id: userId,
        passwordHash: this.hashPassword(randomBytes(32).toString('hex')),
        googleSubject: identity.subject,
        coinBalance: 1000,
        trialGranted: true,
      },
      skipDuplicates: true,
    });

    if (created.count === 0) {
      const concurrentUser = await this.prisma.user.findUnique({
        where: { googleSubject: identity.subject },
        select: { id: true, isBanned: true },
      });
      if (!concurrentUser || concurrentUser.isBanned) {
        throw new ConflictException('Google account could not be created');
      }
      await this.prisma.setCurrentUserId(concurrentUser.id);
      return this.createSession(concurrentUser.id);
    }

    await this.prisma.setCurrentUserId(userId);
    await this.prisma.publicProfile.create({
      data: {
        id: userId,
        handle,
        displayName: identity.displayName?.trim().slice(0, 60) || 'Google User',
      },
    });
    await this.prisma.coinTransaction.create({
      data: {
        userId,
        amount: 1000,
        kind: 'WELCOME_TRIAL',
        reference: 'FIRST_ACCOUNT',
      },
    });
    return this.createSession(userId);
  }

  async me(userId: string) {
    const user = await this.prisma.user.findUniqueOrThrow({
      where: { id: userId },
      select: {
        id: true,
        coinBalance: true,
        trialGranted: true,
        profile: {
          select: {
            handle: true,
            displayName: true,
            avatarUrl: true,
            bio: true,
          },
        },
      },
    });
    if (!user.profile) {
      throw new Error('Authenticated account is missing its public profile');
    }
    return {
      id: user.id,
      ...user.profile,
      coinBalance: user.coinBalance,
      trialGranted: user.trialGranted,
    };
  }

  async logout(userId: string, authorization?: string) {
    const token = authorization?.startsWith('Bearer ')
      ? authorization.slice(7).trim()
      : '';
    if (token) {
      const tokenHash = createHash('sha256').update(token).digest('hex');
      await this.prisma.session.deleteMany({
        where: { userId, tokenHash },
      });
    }
    return { loggedOut: true };
  }

  async refresh(input: { refreshToken?: string }) {
    if (
      typeof input.refreshToken !== 'string' ||
      !/^[a-f0-9]{64}$/i.test(input.refreshToken)
    ) {
      throw new UnauthorizedException('Invalid refresh token');
    }

    const refreshTokenHash = createHash('sha256')
      .update(input.refreshToken)
      .digest('hex');
    const accessToken = randomBytes(32).toString('hex');
    const nextRefreshToken = randomBytes(32).toString('hex');
    const accessTokenHash = createHash('sha256')
      .update(accessToken)
      .digest('hex');
    const nextRefreshTokenHash = createHash('sha256')
      .update(nextRefreshToken)
      .digest('hex');
    const now = new Date();

    const result = await this.prisma.$transaction(async (transaction) => {
      await transaction.$queryRaw`
        SELECT set_config('app.auth_action', 'refresh', true)
      `;
      const session = await transaction.session.findFirst({
        where: {
          refreshTokenHash,
          refreshExpiresAt: { gt: now },
        },
        select: { id: true, userId: true, refreshExpiresAt: true },
      });

      if (!session) {
        const rotated = await transaction.rotatedRefreshToken.findFirst({
          where: { tokenHash: refreshTokenHash, expiresAt: { gt: now } },
          select: { userId: true },
        });
        if (rotated) {
          await transaction.session.deleteMany({
            where: { userId: rotated.userId },
          });
          return { status: 'reused' as const };
        }
        return { status: 'invalid' as const };
      }

      const updated = await transaction.session.updateMany({
        where: {
          id: session.id,
          refreshTokenHash,
          refreshExpiresAt: { gt: now },
        },
        data: {
          tokenHash: accessTokenHash,
          refreshTokenHash: nextRefreshTokenHash,
          expiresAt: new Date(now.getTime() + ACCESS_TOKEN_TTL_MS),
          refreshExpiresAt: new Date(now.getTime() + REFRESH_TOKEN_TTL_MS),
        },
      });

      if (updated.count !== 1) {
        await transaction.session.deleteMany({
          where: { userId: session.userId },
        });
        return { status: 'reused' as const };
      }

      await transaction.rotatedRefreshToken.create({
        data: {
          tokenHash: refreshTokenHash,
          userId: session.userId,
          expiresAt: session.refreshExpiresAt!,
        },
      });
      await transaction.$queryRaw`
        SELECT set_config('app.current_user_id', ${session.userId}, true)
      `;
      const user = await transaction.user.findUniqueOrThrow({
        where: { id: session.userId },
        select: {
          id: true,
          coinBalance: true,
          trialGranted: true,
          profile: {
            select: {
              handle: true,
              displayName: true,
              avatarUrl: true,
              bio: true,
            },
          },
        },
      });
      if (!user.profile) {
        throw new Error('Authenticated account is missing its public profile');
      }
      return {
        status: 'rotated' as const,
        user: {
          id: user.id,
          ...user.profile,
          coinBalance: user.coinBalance,
          trialGranted: user.trialGranted,
        },
        token: accessToken,
        refreshToken: nextRefreshToken,
      };
    });

    if (result.status !== 'rotated') {
      throw new UnauthorizedException(
        result.status === 'reused'
          ? 'Refresh token reuse detected; sessions revoked'
          : 'Invalid refresh token',
      );
    }

    return {
      token: result.token,
      accessToken: result.token,
      refreshToken: result.refreshToken,
      user: result.user,
    };
  }

  private async createSession(userId: string) {
    const token = randomBytes(32).toString('hex');
    const refreshToken = randomBytes(32).toString('hex');
    const tokenHash = createHash('sha256').update(token).digest('hex');
    const refreshTokenHash = createHash('sha256')
      .update(refreshToken)
      .digest('hex');
    const now = Date.now();
    await this.prisma.session.create({
      data: {
        userId,
        tokenHash,
        refreshTokenHash,
        expiresAt: new Date(now + ACCESS_TOKEN_TTL_MS),
        refreshExpiresAt: new Date(now + REFRESH_TOKEN_TTL_MS),
      },
    });
    const user = await this.me(userId);
    return { token, accessToken: token, refreshToken, user };
  }

  private hashPassword(password: string): string {
    const salt = randomBytes(16).toString('hex');
    const derived = scryptSync(password, salt, 64).toString('hex');
    return `scrypt$${salt}$${derived}`;
  }

  private verifyPassword(password: string, stored: string): boolean {
    const parts = stored.split('$');
    if (parts.length !== 3 || parts[0] !== 'scrypt') {
      return false;
    }
    const derived = scryptSync(password, parts[1], 64);
    const actual = Buffer.from(parts[2], 'hex');
    return actual.length === derived.length && timingSafeEqual(actual, derived);
  }
}
