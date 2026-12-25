import { BadRequestException } from '@nestjs/common';
import { PrismaService } from '../database/prisma.service.js';
import { MessagingService } from './messaging.service.js';

describe('MessagingService', () => {
  const sender = {
    id: 'user-1',
    handle: '@user',
    displayName: 'Test User',
  };
  const storedMessage = {
    id: 'message-1',
    conversationId: 'support:user-1',
    senderId: sender.id,
    body: 'Hello',
    createdAt: new Date('2026-12-20T12:00:00.000Z'),
    sender,
  };
  const conversation = {
    id: 'support:user-1',
    kind: 'SUPPORT',
    ownerId: sender.id,
    roomId: null,
    createdAt: new Date(),
    updatedAt: new Date(),
  };

  function createService() {
    const transaction = {
      chatMessage: {
        create: vi.fn().mockResolvedValue(storedMessage),
      },
      conversation: {
        update: vi.fn().mockResolvedValue(conversation),
      },
    };
    const prisma = {
      conversation: {
        upsert: vi.fn().mockResolvedValue(conversation),
      },
      chatMessage: {
        findMany: vi.fn(),
      },
      room: {
        findUnique: vi.fn().mockResolvedValue({
          id: 'late-night',
          hostId: 'host',
          isLive: true,
        }),
      },
      userBlock: {
        findFirst: vi.fn().mockResolvedValue(null),
      },
      $transaction: vi.fn(
        async (callback: (tx: typeof transaction) => Promise<unknown>) =>
          callback(transaction),
      ),
    };
    return {
      service: new MessagingService(prisma as unknown as PrismaService),
      prisma,
      transaction,
    };
  }

  it('creates persistent support messages and returns sender details', async () => {
    const { service, transaction } = createService();

    const result = await service.sendSupportMessage(sender.id, '  Hello  ');

    expect(transaction.chatMessage.create).toHaveBeenCalledWith(
      expect.objectContaining({
        data: {
          conversationId: 'support:user-1',
          senderId: sender.id,
          body: 'Hello',
        },
      }),
    );
    expect(transaction.conversation.update).toHaveBeenCalled();
    expect(result).toMatchObject({
      id: 'message-1',
      senderId: sender.id,
      senderName: 'Test User',
      body: 'Hello',
    });
  });

  it('returns room history in chronological order', async () => {
    const { service, prisma } = createService();
    const newest = {
      ...storedMessage,
      id: 'newest',
      createdAt: new Date('2026-12-20T12:02:00.000Z'),
    };
    const oldest = {
      ...storedMessage,
      id: 'oldest',
      createdAt: new Date('2026-12-20T12:01:00.000Z'),
    };
    prisma.conversation.upsert.mockResolvedValue({
      ...conversation,
      id: 'room:late-night',
      kind: 'ROOM',
      ownerId: null,
      roomId: 'late-night',
    });
    prisma.chatMessage.findMany.mockResolvedValue([newest, oldest]);

    const result = await service.listRoomMessages(sender.id, 'late-night');

    expect(result.map((message) => message.id)).toEqual(['oldest', 'newest']);
    expect(prisma.chatMessage.findMany).toHaveBeenCalledWith(
      expect.objectContaining({ take: 100 }),
    );
  });

  it('rejects invalid message bodies and malformed room ids before persistence', async () => {
    const { service, prisma, transaction } = createService();

    await expect(
      service.sendSupportMessage(sender.id, '  '),
    ).rejects.toBeInstanceOf(BadRequestException);
    await expect(
      service.listRoomMessages(sender.id, 'room/with/slash'),
    ).rejects.toBeInstanceOf(BadRequestException);

    expect(transaction.chatMessage.create).not.toHaveBeenCalled();
    expect(prisma.conversation.upsert).not.toHaveBeenCalled();
  });
});
