import type { CallHandler, ExecutionContext } from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { lastValueFrom, of } from 'rxjs';
import { PrismaService } from './prisma.service.js';
import { RlsContextInterceptor } from './rls-context.interceptor.js';
import { ROLES_KEY } from '../common/roles.decorator.js';
import { SKIP_RLS_CONTEXT_KEY } from '../common/skip-rls-context.decorator.js';

describe('RlsContextInterceptor', () => {
  function createInterceptor() {
    const prisma = {
      withUserContext: vi.fn(
        (_userId: string, operation: () => Promise<unknown>) => operation(),
      ),
      withAdminContext: vi.fn(
        (_userId: string, operation: () => Promise<unknown>) => operation(),
      ),
      withAuthContext: vi.fn(
        (
          _action: 'login' | 'register' | 'refresh' | 'google',
          operation: () => Promise<unknown>,
        ) => operation(),
      ),
    };
    const reflector = {
      getAllAndOverride: vi.fn((key: string) =>
        key === ROLES_KEY ? [] : false,
      ),
    };
    return {
      interceptor: new RlsContextInterceptor(
        prisma as unknown as PrismaService,
        reflector as unknown as Reflector,
      ),
      prisma,
    };
  }

  it('scopes authenticated HTTP handlers to their guard-verified user', async () => {
    const { interceptor, prisma } = createInterceptor();
    const context = {
      getType: () => 'http',
      getHandler: vi.fn(),
      getClass: vi.fn(),
      switchToHttp: () => ({
        getRequest: () => ({ userId: 'user-1', originalUrl: '/api/wallet' }),
      }),
    } as unknown as ExecutionContext;
    const next = { handle: () => of({ ok: true }) } as CallHandler;

    await expect(
      lastValueFrom(interceptor.intercept(context, next)),
    ).resolves.toEqual({ ok: true });
    expect(prisma.withUserContext).toHaveBeenCalledWith(
      'user-1',
      expect.any(Function),
    );
  });

  it('uses a limited auth action context for login without a user session', async () => {
    const { interceptor, prisma } = createInterceptor();
    const context = {
      getType: () => 'http',
      getHandler: vi.fn(),
      getClass: vi.fn(),
      switchToHttp: () => ({
        getRequest: () => ({ originalUrl: '/api/auth/login' }),
      }),
    } as unknown as ExecutionContext;
    const next = { handle: () => of({ token: 'test' }) } as CallHandler;

    await expect(
      lastValueFrom(interceptor.intercept(context, next)),
    ).resolves.toEqual({ token: 'test' });
    expect(prisma.withAuthContext).toHaveBeenCalledWith(
      'login',
      expect.any(Function),
    );
  });

  it('uses a limited auth action context for Google sign-in', async () => {
    const { interceptor, prisma } = createInterceptor();
    const context = {
      getType: () => 'http',
      getHandler: vi.fn(),
      getClass: vi.fn(),
      switchToHttp: () => ({
        getRequest: () => ({ originalUrl: '/api/auth/google' }),
      }),
    } as unknown as ExecutionContext;
    const next = { handle: () => of({ token: 'test' }) } as CallHandler;

    await expect(
      lastValueFrom(interceptor.intercept(context, next)),
    ).resolves.toEqual({ token: 'test' });
    expect(prisma.withAuthContext).toHaveBeenCalledWith(
      'google',
      expect.any(Function),
    );
  });

  it('uses the elevated RLS context only for ADMIN-protected handlers', async () => {
    const { prisma } = createInterceptor();
    const context = {
      getType: () => 'http',
      getHandler: vi.fn(),
      getClass: vi.fn(),
      switchToHttp: () => ({
        getRequest: () => ({ userId: 'admin-1', originalUrl: '/api/admin' }),
      }),
    } as unknown as ExecutionContext;
    const next = { handle: () => of({ users: 1 }) } as CallHandler;
    const reflector = {
      getAllAndOverride: vi.fn((key: string) =>
        key === SKIP_RLS_CONTEXT_KEY
          ? false
          : key === ROLES_KEY
            ? ['ADMIN']
            : [],
      ),
    };
    const adminInterceptor = new RlsContextInterceptor(
      prisma as unknown as PrismaService,
      reflector as unknown as Reflector,
    );

    await expect(
      lastValueFrom(adminInterceptor.intercept(context, next)),
    ).resolves.toEqual({ users: 1 });
    expect(prisma.withAdminContext).toHaveBeenCalledWith(
      'admin-1',
      expect.any(Function),
    );
    expect(prisma.withUserContext).not.toHaveBeenCalled();
  });
});
