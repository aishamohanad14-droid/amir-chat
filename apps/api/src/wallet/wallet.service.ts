import { BadRequestException, Injectable } from '@nestjs/common';
import { createHash } from 'node:crypto';
import { PrismaService } from '../database/prisma.service.js';
import { GooglePlayReceiptVerifier } from './google-play-receipt-verifier.js';

@Injectable()
export class WalletService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly googlePlay: GooglePlayReceiptVerifier,
  ) {}

  get(userId: string) {
    return this.prisma.user.findUniqueOrThrow({
      where: { id: userId },
      select: { coinBalance: true, trialGranted: true },
    });
  }

  transactions(userId: string) {
    return this.prisma.coinTransaction.findMany({
      where: { userId },
      orderBy: { createdAt: 'desc' },
      take: 100,
    });
  }

  async verifyPurchase(
    userId: string,
    input: {
      purchaseToken: string;
      productId: string;
    },
  ) {
    const purchaseTokenHash = createHash('sha256')
      .update(input.purchaseToken)
      .digest('hex');
    const receiptExists = await this.prisma.purchaseReceipt.findUnique({
      where: { tokenHash: purchaseTokenHash },
      select: { tokenHash: true },
    });
    if (receiptExists) {
      throw new BadRequestException('Purchase has already been credited');
    }

    const verified = await this.googlePlay.verifyAndAcknowledge(
      input.purchaseToken,
      input.productId,
    );
    try {
      return await this.prisma.withUserContext(userId, () =>
        this.prisma.$transaction(async (transaction) => {
          const user = await transaction.user.update({
            where: { id: userId },
            data: { coinBalance: { increment: verified.coins } },
            select: { coinBalance: true },
          });
          const receipt = await transaction.coinTransaction.create({
            data: {
              userId,
              amount: verified.coins,
              kind: 'PAID_COINS',
              reference: `google-play:${purchaseTokenHash}`,
            },
            select: { id: true },
          });
          await transaction.purchaseReceipt.create({
            data: {
              tokenHash: purchaseTokenHash,
              productId: verified.productId,
            },
          });
          return {
            ...user,
            transactionId: receipt.id,
            productId: verified.productId,
            coinsCredited: verified.coins,
            orderId: verified.orderId,
            purchasedAt: verified.purchasedAt,
          };
        }),
      );
    } catch (error) {
      if (
        typeof error === 'object' &&
        error !== null &&
        'code' in error &&
        error.code === 'P2002'
      ) {
        throw new BadRequestException('Purchase has already been credited');
      }
      throw error;
    }
  }
}
