import { BadRequestException } from '@nestjs/common';
import { PrismaService } from '../database/prisma.service.js';
import { GooglePlayReceiptVerifier } from './google-play-receipt-verifier.js';
import { WalletService } from './wallet.service.js';

describe('WalletService.verifyPurchase', () => {
  const userId = 'user-1';
  const input = {
    purchaseToken: 'purchase-token-that-is-long-enough',
    productId: 'coins_1000',
  };
  const verifiedPurchase = {
    productId: input.productId,
    coins: 1000,
    orderId: 'GPA.1234-5678-9012-34567',
    purchasedAt: new Date('2026-12-20T12:00:00.000Z'),
  };

  function createService(existingReceipt: { id: string } | null = null) {
    const transaction = {
      user: {
        update: vi.fn().mockResolvedValue({ coinBalance: 2000 }),
      },
      coinTransaction: {
        create: vi.fn().mockResolvedValue({ id: 'transaction-1' }),
      },
      purchaseReceipt: {
        create: vi.fn().mockResolvedValue({ tokenHash: 'receipt-hash' }),
      },
    };
    const prisma = {
      withUserContext: vi.fn(
        (_userId: string, operation: () => Promise<unknown>) => operation(),
      ),
      purchaseReceipt: {
        findUnique: vi.fn().mockResolvedValue(existingReceipt),
      },
      $transaction: vi.fn(
        async (callback: (tx: typeof transaction) => Promise<unknown>) =>
          callback(transaction),
      ),
    };
    const googlePlay = {
      verifyAndAcknowledge: vi.fn().mockResolvedValue(verifiedPurchase),
    };
    return {
      service: new WalletService(
        prisma as unknown as PrismaService,
        googlePlay as unknown as GooglePlayReceiptVerifier,
      ),
      prisma,
      transaction,
      googlePlay,
    };
  }

  it('credits only the product amount returned by Google Play verification', async () => {
    const { service, transaction, googlePlay } = createService();

    const result = await service.verifyPurchase(userId, input);

    expect(googlePlay.verifyAndAcknowledge).toHaveBeenCalledWith(
      input.purchaseToken,
      input.productId,
    );
    expect(transaction.user.update).toHaveBeenCalledWith(
      expect.objectContaining({
        data: { coinBalance: { increment: 1000 } },
      }),
    );
    expect(transaction.coinTransaction.create).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({
          amount: 1000,
          kind: 'PAID_COINS',
          userId,
          reference: expect.stringMatching(/^google-play:[a-f0-9]{64}$/),
        }),
      }),
    );
    expect(transaction.purchaseReceipt.create).toHaveBeenCalledWith({
      data: expect.objectContaining({
        tokenHash: expect.any(String),
        productId: input.productId,
      }),
    });
    expect(result).toMatchObject({
      coinBalance: 2000,
      coinsCredited: 1000,
      productId: input.productId,
    });
  });

  it('refuses a previously credited receipt without verifying or crediting again', async () => {
    const { service, transaction, googlePlay } = createService({
      id: 'existing',
    });

    await expect(service.verifyPurchase(userId, input)).rejects.toBeInstanceOf(
      BadRequestException,
    );

    expect(googlePlay.verifyAndAcknowledge).not.toHaveBeenCalled();
    expect(transaction.user.update).not.toHaveBeenCalled();
  });

  it('rolls back credit if the unique receipt constraint detects a race', async () => {
    const { service, transaction } = createService();
    transaction.purchaseReceipt.create.mockRejectedValue({ code: 'P2002' });

    await expect(service.verifyPurchase(userId, input)).rejects.toBeInstanceOf(
      BadRequestException,
    );

    expect(transaction.user.update).toHaveBeenCalled();
  });
});
