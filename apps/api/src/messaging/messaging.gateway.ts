import {
  OnGatewayConnection,
  OnGatewayDisconnect,
  WebSocketGateway,
  WebSocketServer,
  SubscribeMessage,
  MessageBody,
  ConnectedSocket,
} from '@nestjs/websockets';
import {
  BadRequestException,
  ForbiddenException,
  Logger,
  UnauthorizedException,
  UseGuards,
} from '@nestjs/common';
import { randomInt } from 'node:crypto';
import type { Server, Socket } from 'socket.io';
import { AuthGuard } from '../common/auth.guard.js';
import { MessagingService, type ChatMessageDto } from './messaging.service.js';
import { PrismaService } from '../database/prisma.service.js';

type AuthenticatedSocket = Socket;

@WebSocketGateway({ namespace: '/chat', transports: ['websocket'] })
export class MessagingGateway
  implements OnGatewayConnection<AuthenticatedSocket>, OnGatewayDisconnect
{
  private readonly logger = new Logger(MessagingGateway.name);
  private readonly socketsByUser = new Map<string, Set<string>>();
  private readonly lastGameActionAt = new Map<string, number>();

  @WebSocketServer()
  private server!: Server;

  constructor(
    private readonly auth: AuthGuard,
    private readonly messaging: MessagingService,
    private readonly prisma: PrismaService,
  ) {}

  async handleConnection(client: AuthenticatedSocket): Promise<void> {
    const token = this.getHandshakeToken(client);
    if (!token) {
      client.disconnect(true);
      return;
    }

    try {
      const userId = await this.auth.authenticateToken(token);
      client.data.userId = userId;
      await client.join(`user:${userId}`);
      const sockets = this.socketsByUser.get(userId) ?? new Set<string>();
      const wasOnline = sockets.size > 0;
      sockets.add(client.id);
      this.socketsByUser.set(userId, sockets);
      if (!wasOnline) {
        await this.setPresence(userId, true);
        await this.publishPresence(userId, true);
      }
    } catch (error) {
      if (!(error instanceof UnauthorizedException)) {
        this.logger.warn('WebSocket session validation failed');
      }
      client.disconnect(true);
    }
  }

  async handleDisconnect(client: AuthenticatedSocket): Promise<void> {
    const userId = client.data.userId;
    if (typeof userId !== 'string') return;
    const sockets = this.socketsByUser.get(userId);
    sockets?.delete(client.id);
    if (sockets && sockets.size > 0) return;
    this.socketsByUser.delete(userId);
    await this.setPresence(userId, false);
    await this.publishPresence(userId, false);
  }

  @SubscribeMessage('joinRoom')
  @UseGuards(AuthGuard)
  async joinRoom(
    @ConnectedSocket() client: AuthenticatedSocket,
    @MessageBody() payload: unknown,
  ): Promise<{ joined: boolean }> {
    this.requireUserId(client);
    if (!this.isRecord(payload) || typeof payload.roomId !== 'string') {
      return { joined: false };
    }
    await this.messaging.assertCanAccessRoom(
      this.requireUserId(client),
      payload.roomId,
    );
    const conversationId = await this.messaging.getRoomConversationId(
      this.requireUserId(client),
      payload.roomId,
    );
    await client.join(`room:${payload.roomId}`);
    await client.join(`conversation:${conversationId}`);
    return { joined: true };
  }

  @SubscribeMessage('joinDirectConversation')
  @UseGuards(AuthGuard)
  async joinDirectConversation(
    @ConnectedSocket() client: AuthenticatedSocket,
    @MessageBody() payload: unknown,
  ): Promise<{ joined: boolean }> {
    const userId = this.requireUserId(client);
    if (!this.isRecord(payload) || typeof payload.userId !== 'string') {
      return { joined: false };
    }
    const conversation = await this.messaging.getDirectConversation(
      userId,
      payload.userId,
    );
    await client.join(`direct:${conversation.id}`);
    return { joined: true };
  }

  @SubscribeMessage('joinSupport')
  @UseGuards(AuthGuard)
  async joinSupport(
    @ConnectedSocket() client: AuthenticatedSocket,
  ): Promise<{ joined: boolean }> {
    const userId = this.requireUserId(client);
    const conversationId =
      await this.messaging.getSupportConversationId(userId);
    await client.join(`conversation:${conversationId}`);
    return { joined: true };
  }

  @SubscribeMessage('sendRoomMessage')
  @UseGuards(AuthGuard)
  async sendRoomMessage(
    @ConnectedSocket() client: AuthenticatedSocket,
    @MessageBody() payload: unknown,
  ): Promise<ChatMessageDto> {
    const userId = this.requireUserId(client);
    if (!this.isRecord(payload) || typeof payload.roomId !== 'string') {
      throw new BadRequestException('Room id is required');
    }
    const message = await this.messaging.sendRoomMessage(
      userId,
      payload.roomId,
      payload.body,
    );
    this.server.to(`room:${payload.roomId}`).emit('message', message);
    return message;
  }

  @SubscribeMessage('sendDirectMessage')
  @UseGuards(AuthGuard)
  async sendDirectMessage(
    @ConnectedSocket() client: AuthenticatedSocket,
    @MessageBody() payload: unknown,
  ): Promise<ChatMessageDto> {
    const userId = this.requireUserId(client);
    if (!this.isRecord(payload) || typeof payload.userId !== 'string') {
      throw new BadRequestException('Recipient user id is required');
    }
    const conversation = await this.messaging.getDirectConversation(
      userId,
      payload.userId,
    );
    const message = await this.messaging.sendDirectMessage(
      userId,
      payload.userId,
      payload.body,
    );
    this.server.to(`direct:${conversation.id}`).emit('message', message);
    return message;
  }

  @SubscribeMessage('rollDice')
  @UseGuards(AuthGuard)
  async rollDice(
    @ConnectedSocket() client: AuthenticatedSocket,
    @MessageBody() payload: unknown,
  ): Promise<{ value: number }> {
    return this.rollRoomNumber(client, payload, 'diceRolled', 1, 7);
  }

  @SubscribeMessage('rollLuckyNumber')
  @UseGuards(AuthGuard)
  async rollLuckyNumber(
    @ConnectedSocket() client: AuthenticatedSocket,
    @MessageBody() payload: unknown,
  ): Promise<{ value: number }> {
    return this.rollRoomNumber(client, payload, 'luckyNumberRolled', 1, 1000);
  }

  @SubscribeMessage('sendSupportMessage')
  @UseGuards(AuthGuard)
  async sendSupportMessage(
    @ConnectedSocket() client: AuthenticatedSocket,
    @MessageBody() payload: unknown,
  ): Promise<ChatMessageDto> {
    const userId = this.requireUserId(client);
    const body = this.isRecord(payload) ? payload.body : undefined;
    const message = await this.messaging.sendSupportMessage(userId, body);
    this.server
      .to(`conversation:${message.conversationId}`)
      .emit('message', message);
    return message;
  }

  publishRoomMessage(roomId: string, message: ChatMessageDto): void {
    this.server.to(`room:${roomId}`).emit('message', message);
  }

  publishRoomEvent(roomId: string, event: string, payload: unknown): void {
    this.server.to(`room:${roomId}`).emit(event, payload);
  }

  publishDirectMessage(conversationId: string, message: ChatMessageDto): void {
    this.server.to(`direct:${conversationId}`).emit('message', message);
  }

  publishSupportMessage(message: ChatMessageDto): void {
    this.server
      .to(`conversation:${message.conversationId}`)
      .emit('message', message);
  }

  private getHandshakeToken(client: Socket): string | null {
    const auth = client.handshake.auth;
    if (
      auth &&
      typeof auth === 'object' &&
      typeof auth.token === 'string' &&
      auth.token.trim()
    ) {
      return auth.token.trim();
    }
    const authorization = client.handshake.headers.authorization;
    if (typeof authorization !== 'string') return null;
    const match = /^Bearer\s+(.+)$/i.exec(authorization);
    return match?.[1]?.trim() || null;
  }

  private requireUserId(client: AuthenticatedSocket): string {
    if (typeof client.data.userId !== 'string') {
      throw new UnauthorizedException('Authentication required');
    }
    return client.data.userId;
  }

  private async rollRoomNumber(
    client: AuthenticatedSocket,
    payload: unknown,
    event: 'diceRolled' | 'luckyNumberRolled',
    minimum: number,
    maximumExclusive: number,
  ): Promise<{ value: number }> {
    const userId = this.requireUserId(client);
    if (!this.isRecord(payload) || typeof payload.roomId !== 'string') {
      throw new BadRequestException('Room id is required');
    }
    const roomId = payload.roomId;
    if (!client.rooms.has(`room:${roomId}`)) {
      throw new ForbiddenException('Join the room before using room tools');
    }
    const previousAction = this.lastGameActionAt.get(userId) ?? 0;
    if (Date.now() - previousAction < 1000) {
      throw new BadRequestException('Wait before using another room tool');
    }
    await this.messaging.assertCanAccessRoom(userId, roomId);
    this.lastGameActionAt.set(userId, Date.now());
    const value = randomInt(minimum, maximumExclusive);
    this.publishRoomEvent(roomId, event, {
      userId,
      value,
      createdAt: new Date().toISOString(),
    });
    return { value };
  }

  private async setPresence(userId: string, isOnline: boolean): Promise<void> {
    await this.prisma.withUserContext(userId, () =>
      this.prisma.userPresence.upsert({
        where: { userId },
        create: { userId, isOnline, lastSeenAt: new Date() },
        update: { isOnline, lastSeenAt: new Date() },
      }),
    );
  }

  private async publishPresence(
    userId: string,
    isOnline: boolean,
  ): Promise<void> {
    const friends = await this.prisma.withUserContext(userId, () =>
      this.prisma.friendship.findMany({
        where: { OR: [{ userAId: userId }, { userBId: userId }] },
        select: { userAId: true, userBId: true },
      }),
    );
    const lastSeenAt = new Date().toISOString();
    for (const friendship of friends) {
      const friendId =
        friendship.userAId === userId ? friendship.userBId : friendship.userAId;
      this.server.to(`user:${friendId}`).emit('presenceUpdated', {
        userId,
        isOnline,
        lastSeenAt,
      });
    }
  }

  private isRecord(value: unknown): value is Record<string, unknown> {
    return typeof value === 'object' && value !== null && !Array.isArray(value);
  }
}
