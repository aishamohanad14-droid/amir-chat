import {
  ConnectedSocket,
  MessageBody,
  OnGatewayConnection,
  SubscribeMessage,
  WebSocketGateway,
  WebSocketServer,
} from '@nestjs/websockets';
import { Logger, UnauthorizedException, UseGuards } from '@nestjs/common';
import type { Namespace, Socket } from 'socket.io';
import { AuthGuard } from '../common/auth.guard.js';
import { isConfiguredOriginAllowed } from '../config/cors.policy.js';
import { RoomsService } from './rooms.service.js';

type AuthenticatedSocket = Socket;

@WebSocketGateway({
  namespace: '/rooms',
  transports: ['websocket'],
  cors: {
    origin: (origin, callback) =>
      callback(null, isConfiguredOriginAllowed(origin)),
    credentials: true,
  },
})
export class RoomsGateway implements OnGatewayConnection<AuthenticatedSocket> {
  private readonly logger = new Logger(RoomsGateway.name);

  @WebSocketServer()
  private server!: Namespace;

  constructor(
    private readonly auth: AuthGuard,
    private readonly rooms: RoomsService,
  ) {}

  async handleConnection(client: AuthenticatedSocket): Promise<void> {
    const token = this.getHandshakeToken(client);
    if (!token) {
      client.disconnect(true);
      return;
    }

    try {
      client.data.userId = await this.auth.authenticateToken(token);
      await client.join('rooms:list');
    } catch (error) {
      if (!(error instanceof UnauthorizedException)) {
        this.logger.warn('Room socket session validation failed');
      }
      client.disconnect(true);
    }
  }

  @SubscribeMessage('joinRoom')
  @UseGuards(AuthGuard)
  async joinRoom(
    @ConnectedSocket() client: AuthenticatedSocket,
    @MessageBody() payload: unknown,
  ): Promise<{ joined: boolean }> {
    const userId = this.requireUserId(client);
    if (!this.isRecord(payload) || typeof payload.roomId !== 'string') {
      return { joined: false };
    }
    await this.rooms.assertCanJoin(userId, payload.roomId);
    await client.join(`room:${payload.roomId}:seats`);
    return { joined: true };
  }

  @SubscribeMessage('leaveRoom')
  @UseGuards(AuthGuard)
  async leaveRoom(
    @ConnectedSocket() client: AuthenticatedSocket,
    @MessageBody() payload: unknown,
  ): Promise<{ left: boolean }> {
    this.requireUserId(client);
    if (!this.isRecord(payload) || typeof payload.roomId !== 'string') {
      return { left: false };
    }
    await client.leave(`room:${payload.roomId}:seats`);
    return { left: true };
  }

  publishSeats(roomId: string, seats: unknown[]): void {
    if (!this.server) return;
    this.server.to(`room:${roomId}:seats`).emit('seatsUpdated', seats);
  }

  publishRoomsUpdated(): void {
    if (!this.server) return;
    this.server.to('rooms:list').emit('roomsUpdated');
  }

  publishRoomClosed(roomId: string): void {
    if (!this.server) return;
    this.server.to(`room:${roomId}:seats`).emit('roomClosed', { roomId });
  }

  publishUserBanned(userId: string, roomIds: string[]): void {
    if (!this.server) return;
    for (const roomId of roomIds) {
      this.server
        .to(`room:${roomId}:seats`)
        .emit('participantRemoved', { userId, roomId });
    }
    for (const socket of this.server.sockets.values()) {
      if (socket.data.userId !== userId) continue;
      socket.emit('accountBanned', { userId });
      socket.disconnect(true);
    }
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

  private isRecord(value: unknown): value is Record<string, unknown> {
    return typeof value === 'object' && value !== null && !Array.isArray(value);
  }
}
