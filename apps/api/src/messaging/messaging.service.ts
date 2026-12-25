import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import type { Prisma } from '@prisma/client';
import { PrismaService } from '../database/prisma.service.js';

const messageInclude = {
  sender: { select: { id: true, handle: true, displayName: true } },
} satisfies Prisma.ChatMessageInclude;

type PersistedMessage = Prisma.ChatMessageGetPayload<{
  include: typeof messageInclude;
}>;

const directMessageInclude = {
  sender: { select: { id: true, handle: true, displayName: true } },
} satisfies Prisma.DirectMessageInclude;

type PersistedDirectMessage = Prisma.DirectMessageGetPayload<{
  include: typeof directMessageInclude;
}>;

export interface ChatMessageDto {
  id: string;
  conversationId: string;
  senderId: string;
  senderHandle: string;
  senderName: string;
  body: string;
  createdAt: Date;
}

@Injectable()
export class MessagingService {
  constructor(private readonly prisma: PrismaService) {}

  async listSupportMessages(userId: string): Promise<ChatMessageDto[]> {
    const conversation = await this.getSupportConversation(userId);
    return this.listMessages(conversation.id);
  }

  async sendSupportMessage(
    userId: string,
    body: unknown,
  ): Promise<ChatMessageDto> {
    const validatedBody = this.validateMessageBody(body);
    const conversation = await this.getSupportConversation(userId);
    return this.createMessage(conversation.id, userId, validatedBody);
  }

  async listRoomMessages(
    userId: string,
    roomId: string,
  ): Promise<ChatMessageDto[]> {
    const conversation = await this.getRoomConversation(userId, roomId);
    return this.listMessages(conversation.id);
  }

  async sendRoomMessage(
    userId: string,
    roomId: string,
    body: unknown,
  ): Promise<ChatMessageDto> {
    const validatedBody = this.validateMessageBody(body);
    const conversation = await this.getRoomConversation(userId, roomId);
    return this.createMessage(conversation.id, userId, validatedBody);
  }

  async getSupportConversationId(userId: string): Promise<string> {
    const conversation = await this.getSupportConversation(userId);
    return conversation.id;
  }

  async getRoomConversationId(userId: string, roomId: string): Promise<string> {
    const conversation = await this.getRoomConversation(userId, roomId);
    return conversation.id;
  }

  async assertCanAccessRoom(userId: string, roomId: string): Promise<void> {
    const room = await this.prisma.room.findUnique({
      where: { id: this.validateRoomId(roomId) },
      select: { id: true, hostId: true, isLive: true },
    });
    if (!room) throw new NotFoundException('Room not found');
    if (!room.isLive) throw new ForbiddenException('Room is not live');
    const block = await this.prisma.userBlock.findFirst({
      where: {
        OR: [
          { ownerId: userId, roomId },
          { ownerId: room.hostId, targetUserId: userId },
        ],
      },
      select: { id: true },
    });
    if (block) throw new ForbiddenException('Access to this room is blocked');
  }

  async listDirectConversations(userId: string) {
    const friendships = await this.prisma.friendship.findMany({
      where: { OR: [{ userAId: userId }, { userBId: userId }] },
      select: { userAId: true, userBId: true },
      take: 100,
    });
    const friendIds = friendships.map((friendship) =>
      friendship.userAId === userId ? friendship.userBId : friendship.userAId,
    );
    if (friendIds.length === 0) return [];
    const conversations = await this.prisma.directConversation.findMany({
      where: {
        OR: [
          { userAId: userId, userBId: { in: friendIds } },
          { userBId: userId, userAId: { in: friendIds } },
        ],
      },
      include: {
        userA: {
          select: {
            id: true,
            handle: true,
            displayName: true,
            avatarUrl: true,
          },
        },
        userB: {
          select: {
            id: true,
            handle: true,
            displayName: true,
            avatarUrl: true,
          },
        },
        messages: {
          orderBy: { createdAt: 'desc' },
          take: 1,
        },
      },
      orderBy: { updatedAt: 'desc' },
      take: 100,
    });
    return conversations.map((conversation) => ({
      id: conversation.id,
      friend:
        conversation.userAId === userId
          ? conversation.userB
          : conversation.userA,
      lastMessage: conversation.messages[0] ?? null,
      updatedAt: conversation.updatedAt,
    }));
  }

  async getDirectConversation(userId: string, peerId: string) {
    const conversation = await this.requireDirectConversation(userId, peerId);
    return { id: conversation.id, createdAt: conversation.createdAt };
  }

  async listDirectMessages(
    userId: string,
    peerId: string,
  ): Promise<ChatMessageDto[]> {
    const conversation = await this.requireDirectConversation(userId, peerId);
    const messages = await this.prisma.directMessage.findMany({
      where: { conversationId: conversation.id },
      orderBy: { createdAt: 'desc' },
      take: 100,
      include: directMessageInclude,
    });
    return messages.reverse().map((message) => this.toDirectDto(message));
  }

  async sendDirectMessage(
    userId: string,
    peerId: string,
    rawBody: unknown,
  ): Promise<ChatMessageDto> {
    const body = this.validateMessageBody(rawBody);
    return this.prisma.$transaction(async (transaction) => {
      const conversation = await this.requireDirectConversation(userId, peerId);
      const message = await transaction.directMessage.create({
        data: {
          conversationId: conversation.id,
          senderId: userId,
          body,
        },
        include: directMessageInclude,
      });
      await transaction.directConversation.update({
        where: { id: conversation.id },
        data: { updatedAt: new Date() },
      });
      await transaction.appNotification.create({
        data: {
          recipientId: peerId,
          actorId: userId,
          type: 'DIRECT_MESSAGE',
          title: 'New message',
          body: body.slice(0, 500),
          metadata: { conversationId: conversation.id },
        },
      });
      return this.toDirectDto(message);
    });
  }

  private async requireDirectConversation(userId: string, peerId: string) {
    if (!peerId || peerId === userId) {
      throw new BadRequestException(
        'A direct conversation requires another user',
      );
    }
    const pair =
      userId < peerId
        ? { userAId: userId, userBId: peerId }
        : { userAId: peerId, userBId: userId };
    const [friendship, block] = await Promise.all([
      this.prisma.friendship.findUnique({
        where: { userAId_userBId: pair },
        select: { userAId: true },
      }),
      this.prisma.userBlock.findFirst({
        where: {
          OR: [
            { ownerId: userId, targetUserId: peerId },
            { ownerId: peerId, targetUserId: userId },
          ],
        },
        select: { id: true },
      }),
    ]);
    if (block) throw new ForbiddenException('Direct messaging is blocked');
    if (!friendship) {
      throw new ForbiddenException('Add this user as a friend first');
    }
    return this.prisma.directConversation.upsert({
      where: { userAId_userBId: pair },
      create: pair,
      update: {},
    });
  }

  private async getSupportConversation(userId: string) {
    const id = `support:${userId}`;
    const conversation = await this.prisma.conversation.upsert({
      where: { id },
      update: {},
      create: { id, kind: 'SUPPORT', ownerId: userId },
    });
    if (conversation.kind !== 'SUPPORT' || conversation.ownerId !== userId) {
      throw new NotFoundException('Support conversation not found');
    }
    return conversation;
  }

  private async getRoomConversation(userId: string, roomId: string) {
    const normalizedRoomId = this.validateRoomId(roomId);
    await this.assertCanAccessRoom(userId, normalizedRoomId);
    const id = `room:${normalizedRoomId}`;
    const conversation = await this.prisma.conversation.upsert({
      where: { id },
      update: {},
      create: { id, kind: 'ROOM', roomId: normalizedRoomId },
    });
    if (
      conversation.kind !== 'ROOM' ||
      conversation.roomId !== normalizedRoomId
    ) {
      throw new NotFoundException('Room conversation not found');
    }
    return conversation;
  }

  private async listMessages(
    conversationId: string,
  ): Promise<ChatMessageDto[]> {
    const messages = await this.prisma.chatMessage.findMany({
      where: { conversationId },
      orderBy: { createdAt: 'desc' },
      take: 100,
      include: messageInclude,
    });
    return messages.reverse().map((message) => this.toDto(message));
  }

  private async createMessage(
    conversationId: string,
    senderId: string,
    body: string,
  ): Promise<ChatMessageDto> {
    const message = await this.prisma.$transaction(async (transaction) => {
      const saved = await transaction.chatMessage.create({
        data: { conversationId, senderId, body },
        include: messageInclude,
      });
      await transaction.conversation.update({
        where: { id: conversationId },
        data: { updatedAt: new Date() },
      });
      return saved;
    });
    return this.toDto(message);
  }

  private validateMessageBody(rawBody: unknown): string {
    if (typeof rawBody !== 'string') {
      throw new BadRequestException('Message body must be text');
    }
    const body = rawBody.trim();
    if (body.length === 0 || body.length > 4000) {
      throw new BadRequestException(
        'Message body must contain between 1 and 4000 characters',
      );
    }
    return body;
  }

  private validateRoomId(roomId: string): string {
    const normalized = roomId.trim();
    if (normalized !== roomId || !/^[a-zA-Z0-9._-]{1,128}$/.test(normalized)) {
      throw new BadRequestException('Room id is invalid');
    }
    return normalized;
  }

  private toDto(message: PersistedMessage): ChatMessageDto {
    return {
      id: message.id,
      conversationId: message.conversationId,
      senderId: message.sender.id,
      senderHandle: message.sender.handle,
      senderName: message.sender.displayName,
      body: message.body,
      createdAt: message.createdAt,
    };
  }

  private toDirectDto(message: PersistedDirectMessage): ChatMessageDto {
    return {
      id: message.id,
      conversationId: message.conversationId,
      senderId: message.sender.id,
      senderHandle: message.sender.handle,
      senderName: message.sender.displayName,
      body: message.body,
      createdAt: message.createdAt,
    };
  }
}
