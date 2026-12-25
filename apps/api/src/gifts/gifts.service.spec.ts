import { BadRequestException } from '@nestjs/common';
import { PrismaService } from '../database/prisma.service.js';
import { GiftsService } from './gifts.service.js';

describe('GiftsService.send', () => {
  const gift = {
    id: 'rose',
    nameEn: 'Rose',
    nameAr: 'وردة',
    price: 12,
    category: 'warm',
    icon: 'gift',
    createdAt: new Date(),
  };

  function createService(debitCount: number) {
    const now = new Date('2026-12-23T12:00:00.000Z');
    const senderProfile = {
      id: 'sender',
      handle: '@sender',
      displayName: 'Sender',
    };
    const receiverProfile = {
      id: 'receiver',
      displayName: 'Receiver',
    };
    const transaction = {
      user: {
        updateMany: vi.fn().mockResolvedValue({ count: debitCount }),
        findUniqueOrThrow: vi.fn().mockResolvedValue({ coinBalance: 88 }),
      },
      coinTransaction: { create: vi.fn().mockResolvedValue({}) },
      giftTransaction: {
        create: vi.fn().mockResolvedValue({
          id: 'gift-transaction',
          createdAt: now,
        }),
      },
      conversation: {
        upsert: vi.fn().mockResolvedValue({ id: 'room:late-night' }),
        update: vi.fn().mockResolvedValue({}),
      },
      publicProfile: {
        findUniqueOrThrow: vi.fn().mockResolvedValue(senderProfile),
      },
      chatMessage: {
        create: vi.fn().mockResolvedValue({
          id: 'message-1',
          conversationId: 'room:late-night',
          body: 'Sender sent Rose to Receiver.',
          createdAt: now,
          sender: senderProfile,
        }),
      },
      appNotification: { create: vi.fn().mockResolvedValue({}) },
    };
    const prisma = {
      gift: {
        createMany: vi.fn().mockResolvedValue({ count: 0 }),
        findUnique: vi.fn().mockResolvedValue(gift),
      },
      publicProfile: {
        findUnique: vi.fn().mockResolvedValue(receiverProfile),
      },
      room: {
        findUnique: vi.fn().mockResolvedValue({
          id: 'late-night',
          hostId: 'host',
          isLive: true,
        }),
      },
      roomSeat: {
        findUnique: vi.fn().mockResolvedValue({ userId: 'receiver' }),
      },
      userBlock: {
        findFirst: vi.fn().mockResolvedValue(null),
      },
      $transaction: vi.fn(
        async (callback: (tx: typeof transaction) => Promise<unknown>) =>
          callback(transaction),
      ),
    };
    const messagingGateway = {
      publishRoomMessage: vi.fn(),
      publishRoomEvent: vi.fn(),
    };
    return {
      service: new GiftsService(
        prisma as unknown as PrismaService,
        messagingGateway as never,
      ),
      prisma,
      transaction,
      messagingGateway,
    };
  }

  it('debits only when the database atomically confirms sufficient balance', async () => {
    const { service, transaction, messagingGateway } = createService(1);

    const result = await service.send(
      'sender',
      'rose',
      'receiver',
      'late-night',
    );

    expect(transaction.user.updateMany).toHaveBeenCalledWith({
      where: { id: 'sender', coinBalance: { gte: gift.price } },
      data: { coinBalance: { decrement: gift.price } },
    });
    expect(transaction.coinTransaction.create).toHaveBeenCalled();
    expect(transaction.giftTransaction.create).toHaveBeenCalled();
    expect(transaction.chatMessage.create).toHaveBeenCalled();
    expect(transaction.appNotification.create).toHaveBeenCalled();
    expect(messagingGateway.publishRoomEvent).toHaveBeenCalledWith(
      'late-night',
      'giftSent',
      expect.objectContaining({ roomId: 'late-night' }),
    );
    expect(result).toMatchObject({ coinBalance: 88, gift: { id: 'rose' } });
  });

  it('rejects a debit that loses the balance race without recording a gift', async () => {
    const { service, transaction } = createService(0);

    await expect(
      service.send('sender', 'rose', 'receiver', 'late-night'),
    ).rejects.toBeInstanceOf(BadRequestException);

    expect(transaction.coinTransaction.create).not.toHaveBeenCalled();
    expect(transaction.giftTransaction.create).not.toHaveBeenCalled();
    expect(transaction.user.findUniqueOrThrow).not.toHaveBeenCalled();
  });

  it('does not send a gift unless the recipient is seated in a live room', async () => {
    const { service, prisma, transaction } = createService(1);
    prisma.roomSeat.findUnique.mockResolvedValue(null);

    await expect(
      service.send('sender', 'rose', 'receiver', 'late-night'),
    ).rejects.toBeInstanceOf(BadRequestException);

    expect(transaction.user.updateMany).not.toHaveBeenCalled();
  });
});
