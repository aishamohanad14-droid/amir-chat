import { BadRequestException, Injectable } from '@nestjs/common';
import { PrismaService } from '../database/prisma.service.js';

const VIP_TIERS = [
  { tier: 1, name: 'VIP 1', priceCoins: 8000 },
  { tier: 2, name: 'VIP 2', priceCoins: 20000 },
] as const;

const NOBILITY_TIERS = [
  { tier: 'BRONZE', name: 'Bronze', priceCoins: 500_000 },
  { tier: 'SILVER', name: 'Silver', priceCoins: 5_000_000 },
  { tier: 'GOLD', name: 'Gold', priceCoins: 10_000_000 },
  { tier: 'DIAMOND', name: 'Diamond', priceCoins: 20_000_000 },
  { tier: 'LEGENDARY', name: 'Legendary', priceCoins: 40_000_000 },
  { tier: 'ROYAL', name: 'Royal', priceCoins: 80_000_000 },
] as const;

const SUBSCRIPTION_DAYS = 30;
const NOBILITY_RANK = new Map(
  NOBILITY_TIERS.map(({ tier }, index) => [tier, index]),
);

@Injectable()
export class VipService {
  constructor(private readonly prisma: PrismaService) {}

  async getVip(userId: string) {
    const [wallet, active] = await Promise.all([
      this.prisma.user.findUniqueOrThrow({
        where: { id: userId },
        select: { coinBalance: true },
      }),
      this.prisma.vipSubscription.findFirst({
        where: {
          userId,
          startsAt: { lte: new Date() },
          expiresAt: { gt: new Date() },
        },
        orderBy: { expiresAt: 'desc' },
      }),
    ]);
    return { wallet, active };
  }

  vipCatalog() {
    return {
      durationDays: SUBSCRIPTION_DAYS,
      tiers: VIP_TIERS,
      pricingNote:
        'VIP 1 and VIP 2 prices use the coin thresholds shown in the supplied design.',
    };
  }

  async subscribeVip(userId: string, tier: number) {
    const product = VIP_TIERS.find((item) => item.tier === tier);
    if (!product) throw new BadRequestException('VIP tier is invalid');
    const now = new Date();

    return this.prisma.$transaction(async (transaction) => {
      const current = await transaction.vipSubscription.findFirst({
        where: { userId, expiresAt: { gt: now } },
        orderBy: { expiresAt: 'desc' },
      });
      if (current && tier < current.tier) {
        throw new BadRequestException(
          'An active higher VIP tier cannot be downgraded',
        );
      }

      const debit = await transaction.user.updateMany({
        where: { id: userId, coinBalance: { gte: product.priceCoins } },
        data: { coinBalance: { decrement: product.priceCoins } },
      });
      if (debit.count !== 1) {
        throw new BadRequestException('Not enough coins');
      }

      const startsAt = current?.expiresAt ?? now;
      const expiresAt = new Date(
        startsAt.getTime() + SUBSCRIPTION_DAYS * 24 * 60 * 60 * 1000,
      );
      const subscription = await transaction.vipSubscription.create({
        data: { userId, tier, startsAt, expiresAt },
      });
      await transaction.coinTransaction.create({
        data: {
          userId,
          amount: -product.priceCoins,
          kind: 'VIP_SUBSCRIPTION',
          reference: subscription.id,
        },
      });
      const wallet = await transaction.user.findUniqueOrThrow({
        where: { id: userId },
        select: { coinBalance: true },
      });
      return { wallet, subscription };
    });
  }

  async getNobility(userId: string) {
    const [wallet, active] = await Promise.all([
      this.prisma.user.findUniqueOrThrow({
        where: { id: userId },
        select: { coinBalance: true },
      }),
      this.prisma.nobilitySubscription.findFirst({
        where: {
          userId,
          startsAt: { lte: new Date() },
          expiresAt: { gt: new Date() },
        },
        orderBy: { expiresAt: 'desc' },
      }),
    ]);
    return { wallet, active };
  }

  nobilityCatalog() {
    return { durationDays: SUBSCRIPTION_DAYS, tiers: NOBILITY_TIERS };
  }

  async subscribeNobility(userId: string, tier: string) {
    const product = NOBILITY_TIERS.find((item) => item.tier === tier);
    if (!product) throw new BadRequestException('Nobility tier is invalid');
    const now = new Date();

    return this.prisma.$transaction(async (transaction) => {
      const current = await transaction.nobilitySubscription.findFirst({
        where: { userId, expiresAt: { gt: now } },
        orderBy: { expiresAt: 'desc' },
      });
      if (
        current &&
        (NOBILITY_RANK.get(product.tier) ?? -1) <
          (NOBILITY_RANK.get(
            current.tier as (typeof NOBILITY_TIERS)[number]['tier'],
          ) ?? -1)
      ) {
        throw new BadRequestException(
          'An active higher nobility tier cannot be downgraded',
        );
      }

      const debit = await transaction.user.updateMany({
        where: { id: userId, coinBalance: { gte: product.priceCoins } },
        data: { coinBalance: { decrement: product.priceCoins } },
      });
      if (debit.count !== 1) {
        throw new BadRequestException('Not enough coins');
      }

      const startsAt = current?.expiresAt ?? now;
      const expiresAt = new Date(
        startsAt.getTime() + SUBSCRIPTION_DAYS * 24 * 60 * 60 * 1000,
      );
      const subscription = await transaction.nobilitySubscription.create({
        data: { userId, tier, startsAt, expiresAt },
      });
      await transaction.coinTransaction.create({
        data: {
          userId,
          amount: -product.priceCoins,
          kind: 'NOBILITY_SUBSCRIPTION',
          reference: subscription.id,
        },
      });
      const wallet = await transaction.user.findUniqueOrThrow({
        where: { id: userId },
        select: { coinBalance: true },
      });
      return { wallet, subscription };
    });
  }
}
