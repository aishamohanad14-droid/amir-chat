import type { ExecutionContext } from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { AdminController } from './admin.controller.js';
import { PrismaService } from '../database/prisma.service.js';
import { RolesGuard } from '../common/roles.guard.js';

describe('AdminController authorization', () => {
  const defaultHandler = Object.getOwnPropertyDescriptor(
    AdminController.prototype,
    'users',
  )!.value as Function;
  const setUserStatusHandler = Object.getOwnPropertyDescriptor(
    AdminController.prototype,
    'setUserStatus',
  )!.value as Function;
  const closeRoomHandler = Object.getOwnPropertyDescriptor(
    AdminController.prototype,
    'closeRoom',
  )!.value as Function;

  function createContext(handler: Function = defaultHandler) {
    const request = { userId: 'user-1' };
    return {
      getHandler: () => handler,
      getClass: () => AdminController,
      switchToHttp: () => ({ getRequest: () => request }),
    } as unknown as ExecutionContext;
  }

  it('returns 403 for a database-backed USER role', async () => {
    const prisma = {
      withUserContext: vi.fn(
        (_userId: string, operation: () => Promise<unknown>) => operation(),
      ),
      user: {
        findUnique: vi.fn().mockResolvedValue({ role: 'USER' }),
      },
    };
    const reflector = {
      getAllAndOverride: vi.fn().mockReturnValue(['ADMIN']),
    };
    const guard = new RolesGuard(
      reflector as unknown as Reflector,
      prisma as unknown as PrismaService,
    );

    await expect(guard.canActivate(createContext())).rejects.toMatchObject({
      status: 403,
    });
    expect(prisma.user.findUnique).toHaveBeenCalledWith({
      where: { id: 'user-1' },
      select: { role: true },
    });
  });

  it('allows only a database-backed ADMIN role', async () => {
    const prisma = {
      withUserContext: vi.fn(
        (_userId: string, operation: () => Promise<unknown>) => operation(),
      ),
      user: {
        findUnique: vi.fn().mockResolvedValue({ role: 'ADMIN' }),
      },
    };
    const guard = new RolesGuard(
      {
        getAllAndOverride: vi.fn().mockReturnValue(['ADMIN']),
      } as unknown as Reflector,
      prisma as unknown as PrismaService,
    );

    await expect(guard.canActivate(createContext())).resolves.toBe(true);
  });

  it.each([
    ['ban/unban', setUserStatusHandler],
    ['close room', closeRoomHandler],
  ])('returns 403 for USER requests to %s actions', async (_name, handler) => {
    const prisma = {
      withUserContext: vi.fn(
        (_userId: string, operation: () => Promise<unknown>) => operation(),
      ),
      user: {
        findUnique: vi.fn().mockResolvedValue({ role: 'USER' }),
      },
    };
    const guard = new RolesGuard(
      new Reflector(),
      prisma as unknown as PrismaService,
    );

    await expect(guard.canActivate(createContext(handler))).rejects.toMatchObject({
      status: 403,
    });
  });
});
