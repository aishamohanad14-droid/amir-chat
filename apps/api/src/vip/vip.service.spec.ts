import { BadRequestException } from '@nestjs/common';
import { PrismaService } from '../database/prisma.service.js';
import { VipService } from './vip.service.js';

describe('VipService subscriptions', () => {
  function createService(debitCount: number) {
    const transaction = {
      user: {
        updateMany: vi.fn().mockResolvedValue({ count: debitCount }),
        findUniqueOrThrow: vi.fn().mockResolvedValue({ coinBalance: 12_000 }),
      },
      vipSubscription: {
        findFirst: vi.fn().mockResolvedValue(null),
        create: vi.fn().mockResolvedValue({ id: 'vip-subscription' }),
      },
      nobilitySubscription: {
        findFirst: vi.fn().mockResolvedValue(null),
        create: vi.fn().mockResolvedValue({ id: 'nobility-subscription' }),
      },
      coinTransaction: { create: vi.fn().mockResolvedValue({}) },
    };
    const prisma = {
      ...transaction,
      $transaction: vi.fn(
        async (callback: (tx: typeof transaction) => Promise<unknown>) =>
          callback(transaction),
      ),
    };
    return {
      service: new VipService(prisma as unknown as PrismaService),
      transaction,
    };
  }

  it('debits the wallet and records the VIP subscription in one transaction', async () => {
    const { service, transaction } = createService(1);

    await service.subscribeVip('user-1', 1);

    expect(transaction.user.updateMany).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { id: 'user-1', coinBalance: { gte: 8000 } },
      }),
    );
    expect(transaction.vipSubscription.create).toHaveBeenCalled();
    expect(transaction.coinTransaction.create).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({
          userId: 'user-1',
          amount: -8000,
          kind: 'VIP_SUBSCRIPTION',
        }),
      }),
    );
  });

  it('does not create a subscription when the atomic wallet debit fails', async () => {
    const { service, transaction } = createService(0);

    await expect(service.subscribeVip('user-1', 1)).rejects.toBeInstanceOf(
      BadRequestException,
    );

    expect(transaction.vipSubscription.create).not.toHaveBeenCalled();
    expect(transaction.coinTransaction.create).not.toHaveBeenCalled();
  });

  it('does not create a nobility subscription without sufficient coins', async () => {
    const { service, transaction } = createService(0);

    await expect(
      service.subscribeNobility('user-1', 'BRONZE'),
    ).rejects.toBeInstanceOf(BadRequestException);

    expect(transaction.nobilitySubscription.create).not.toHaveBeenCalled();
    expect(transaction.coinTransaction.create).not.toHaveBeenCalled();
  });
});
