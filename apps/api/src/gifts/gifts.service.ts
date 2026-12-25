import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../database/prisma.service.js';
import { MessagingGateway } from '../messaging/messaging.gateway.js';

@Injectable()
export class GiftsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly messagingGateway: MessagingGateway,
  ) {}

  async list() {
    await this.seed();
    return this.prisma.gift.findMany({ orderBy: { price: 'asc' } });
  }

  async send(
    senderId: string,
    giftId: string,
    receiverId: string,
    roomId: string,
  ) {
    if (senderId === receiverId) {
      throw new BadRequestException('You cannot send a gift to yourself');
    }
    await this.seed();
    const [gift, room, receiver] = await Promise.all([
      this.prisma.gift.findUnique({ where: { id: giftId } }),
      this.prisma.room.findUnique({
        where: { id: roomId },
        select: { id: true, hostId: true, isLive: true },
      }),
      this.prisma.publicProfile.findUnique({
        where: { id: receiverId },
        select: { id: true, displayName: true },
      }),
    ]);
    if (!gift) {
      throw new NotFoundException('Gift not found');
    }
    if (!room) throw new NotFoundException('Room not found');
    if (!room.isLive) throw new ForbiddenException('Room is not live');
    if (!receiver) throw new NotFoundException('Receiver not found');

    const recipientSeat = await this.prisma.roomSeat.findUnique({
      where: { roomId_userId: { roomId, userId: receiverId } },
      select: { userId: true },
    });
    if (!recipientSeat) {
      throw new BadRequestException('The recipient must be seated in the room');
    }
    const block = await this.prisma.userBlock.findFirst({
      where: {
        OR: [
          { ownerId: senderId, roomId },
          { ownerId: room.hostId, targetUserId: senderId },
          { ownerId: senderId, targetUserId: receiverId },
          { ownerId: receiverId, targetUserId: senderId },
        ],
      },
      select: { id: true },
    });
    if (block) throw new ForbiddenException('The gift is blocked');

    const result = await this.prisma.$transaction(async (tx) => {
      const debit = await tx.user.updateMany({
        where: { id: senderId, coinBalance: { gte: gift.price } },
        data: { coinBalance: { decrement: gift.price } },
      });
      if (debit.count !== 1) {
        throw new BadRequestException('Not enough coins');
      }
      await tx.coinTransaction.create({
        data: {
          userId: senderId,
          amount: -gift.price,
          kind: 'GIFT_SENT',
          reference: giftId,
        },
      });
      const giftTransaction = await tx.giftTransaction.create({
        data: {
          senderId,
          receiverId,
          giftId,
          roomId,
          coins: gift.price,
        },
      });
      const conversation = await tx.conversation.upsert({
        where: { id: `room:${roomId}` },
        create: { id: `room:${roomId}`, kind: 'ROOM', roomId },
        update: {},
        select: { id: true },
      });
      const sender = await tx.publicProfile.findUniqueOrThrow({
        where: { id: senderId },
        select: { id: true, handle: true, displayName: true },
      });
      const message = await tx.chatMessage.create({
        data: {
          conversationId: conversation.id,
          senderId,
          body: `${sender.displayName} sent ${gift.nameEn} to ${receiver.displayName}.`,
        },
        include: {
          sender: { select: { id: true, handle: true, displayName: true } },
        },
      });
      await tx.conversation.update({
        where: { id: conversation.id },
        data: { updatedAt: new Date() },
      });
      await tx.appNotification.create({
        data: {
          recipientId: receiverId,
          actorId: senderId,
          type: 'GIFT_RECEIVED',
          title: 'Gift received',
          body: `${sender.displayName} sent you ${gift.nameEn}.`,
          metadata: { giftId, roomId, giftTransactionId: giftTransaction.id },
        },
      });
      const wallet = await tx.user.findUniqueOrThrow({
        where: { id: senderId },
        select: { coinBalance: true },
      });
      return {
        wallet,
        sender,
        receiver,
        gift,
        giftTransaction,
        message: {
          id: message.id,
          conversationId: message.conversationId,
          senderId: message.sender.id,
          senderHandle: message.sender.handle,
          senderName: message.sender.displayName,
          body: message.body,
          createdAt: message.createdAt,
        },
      };
    });
    this.messagingGateway.publishRoomMessage(roomId, result.message);
    this.messagingGateway.publishRoomEvent(roomId, 'giftSent', {
      roomId,
      giftTransactionId: result.giftTransaction.id,
      gift: {
        id: result.gift.id,
        nameEn: result.gift.nameEn,
        nameAr: result.gift.nameAr,
        icon: result.gift.icon,
        price: result.gift.price,
      },
      sender: result.sender,
      receiver: result.receiver,
      createdAt: result.giftTransaction.createdAt,
      coinBalance: result.wallet.coinBalance,
    });
    return { coinBalance: result.wallet.coinBalance, gift: result.gift };
  }

  private async seed() {
    const gifts = [
      ['rose', 'Rose', 'وردة', 12, 'warm'],
      ['coffee', 'Coffee', 'قهوة', 24, 'warm'],
      ['spark', 'Spark', 'بريق', 36, 'warm'],
      ['moon', 'Moonlight', 'ضوء القمر', 68, 'special'],
      ['crown', 'Golden crown', 'تاج ذهبي', 120, 'special'],
    ] as const;
    await this.prisma.gift.createMany({
      data: gifts.map(([id, nameEn, nameAr, price, category]) => ({
        id,
        nameEn,
        nameAr,
        price,
        category,
      })),
      skipDuplicates: true,
    });
  }
}
