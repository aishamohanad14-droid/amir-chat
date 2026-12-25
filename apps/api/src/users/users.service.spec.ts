import { BadRequestException } from '@nestjs/common';
import { PrismaService } from '../database/prisma.service.js';
import { UsersService } from './users.service.js';

describe('UsersService blocks', () => {
  function createService() {
    const transaction = {
      userBlock: { createMany: vi.fn().mockResolvedValue({ count: 1 }) },
      friendship: { deleteMany: vi.fn().mockResolvedValue({ count: 1 }) },
    };
    const prisma = {
      publicProfile: {
        findUnique: vi.fn().mockResolvedValue({ id: 'target' }),
      },
      room: { findUnique: vi.fn().mockResolvedValue({ id: 'room-1' }) },
      userBlock: { createMany: vi.fn().mockResolvedValue({ count: 1 }) },
      $transaction: vi.fn(
        async (callback: (tx: typeof transaction) => Promise<unknown>) =>
          callback(transaction),
      ),
    };
    return {
      service: new UsersService(prisma as unknown as PrismaService),
      prisma,
      transaction,
    };
  }

  it('creates a server-side user block and removes the friendship', async () => {
    const { service, transaction } = createService();

    await expect(service.blockUser('owner', 'target')).resolves.toEqual({
      blocked: true,
      userId: 'target',
    });

    expect(transaction.userBlock.createMany).toHaveBeenCalledWith({
      data: { ownerId: 'owner', targetUserId: 'target' },
      skipDuplicates: true,
    });
    expect(transaction.friendship.deleteMany).toHaveBeenCalled();
  });

  it('creates room blocks without requiring table update privileges', async () => {
    const { service, prisma } = createService();

    await expect(service.blockRoom('owner', 'room-1')).resolves.toEqual({
      blocked: true,
      roomId: 'room-1',
    });

    expect(prisma.userBlock.createMany).toHaveBeenCalledWith({
      data: { ownerId: 'owner', roomId: 'room-1' },
      skipDuplicates: true,
    });
  });

  it('rejects self-blocking before performing database writes', async () => {
    const { service, prisma } = createService();

    await expect(service.blockUser('owner', 'owner')).rejects.toBeInstanceOf(
      BadRequestException,
    );

    expect(prisma.$transaction).not.toHaveBeenCalled();
  });
});
