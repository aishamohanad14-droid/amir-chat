import {
  BadRequestException,
  Injectable,
  Logger,
  NotFoundException,
} from '@nestjs/common';
import { RoomServiceClient } from 'livekit-server-sdk';
import { PrismaService } from '../database/prisma.service.js';
import { RoomsGateway } from '../rooms/rooms.gateway.js';

@Injectable()
export class AdminService {
  private readonly logger = new Logger(AdminService.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly roomsGateway: RoomsGateway,
  ) {}

  async overview() {
    const [users, rooms, liveRooms] = await Promise.all([
      this.prisma.user.count(),
      this.prisma.room.count(),
      this.prisma.room.count({ where: { isLive: true } }),
    ]);

    return { users, rooms, liveRooms };
  }

  users() {
    return this.prisma.publicProfile.findMany({
      take: 100,
      orderBy: { createdAt: 'desc' },
      select: {
        id: true,
        handle: true,
        displayName: true,
        avatarUrl: true,
        createdAt: true,
        user: {
          select: {
            role: true,
            coinBalance: true,
            createdAt: true,
            isBanned: true,
          },
        },
      },
    });
  }

  rooms() {
    return this.prisma.room.findMany({
      take: 100,
      orderBy: { createdAt: 'desc' },
      include: {
        host: {
          select: {
            id: true,
            handle: true,
            displayName: true,
          },
        },
      },
    });
  }

  async setUserBanned(adminId: string, userId: string, banned: boolean) {
    if (typeof banned !== 'boolean') {
      throw new BadRequestException('banned must be a boolean');
    }
    if (banned && adminId === userId) {
      throw new BadRequestException('Administrators cannot ban themselves');
    }

    const result = await this.prisma.withAdminContext(adminId, () =>
      this.prisma.$transaction(async (transaction) => {
        const user = await transaction.user.findUnique({
          where: { id: userId },
          select: { id: true, role: true, isBanned: true },
        });
        if (!user) throw new NotFoundException('User not found');
        if (banned && user.role === 'ADMIN') {
          throw new BadRequestException('Administrator accounts cannot be banned here');
        }
        if (user.isBanned === banned) {
          return { changed: false, roomIds: [] as string[] };
        }

        await transaction.user.update({
          where: { id: userId },
          data: { isBanned: banned },
        });
        if (!banned) {
          return { changed: true, roomIds: [] as string[] };
        }

        await transaction.session.deleteMany({ where: { userId } });
        const occupiedRooms = await transaction.roomSeat.findMany({
          where: { userId },
          select: { roomId: true },
        });
        await transaction.roomSeat.deleteMany({ where: { userId } });
        return {
          changed: true,
          roomIds: [...new Set(occupiedRooms.map(({ roomId }) => roomId))],
        };
      }),
    );

    let liveKitEvicted = true;
    if (banned && result.changed) {
      for (const roomId of result.roomIds) {
        if (!(await this.removeLiveKitParticipant(roomId, userId))) {
          liveKitEvicted = false;
        }
        this.roomsGateway.publishSeats(
          roomId,
          await this.prisma.withAdminContext(adminId, () =>
            this.prisma.roomSeat.findMany({
            where: { roomId },
            orderBy: { seatIndex: 'asc' },
            include: {
              user: {
                select: {
                  id: true,
                  handle: true,
                  displayName: true,
                  avatarUrl: true,
                },
              },
            },
            }),
          ),
        );
      }
      this.roomsGateway.publishUserBanned(userId, result.roomIds);
    }
    return { userId, banned, changed: result.changed, liveKitEvicted };
  }

  async closeRoom(adminId: string, roomId: string) {
    const result = await this.prisma.withAdminContext(adminId, () =>
      this.prisma.$transaction(async (transaction) => {
        const rows = await transaction.$queryRaw<{ id: string }[]>`
          SELECT "id" FROM "Room" WHERE "id" = ${roomId} FOR UPDATE
        `;
        if (rows.length === 0) throw new NotFoundException('Room not found');

        const room = await transaction.room.findUnique({
          where: { id: roomId },
          select: { id: true, isLive: true },
        });
        if (!room) throw new NotFoundException('Room not found');
        if (!room.isLive) return { closed: false };

        await transaction.room.update({
          where: { id: roomId },
          data: { isLive: false },
        });
        await transaction.roomSeat.deleteMany({ where: { roomId } });
        return { closed: true };
      }),
    );

    let liveKitClosed = false;
    if (result.closed) {
      liveKitClosed = await this.closeLiveKitRoom(roomId);
      this.roomsGateway.publishSeats(roomId, []);
      this.roomsGateway.publishRoomClosed(roomId);
    }
    return { roomId, ...result, liveKitClosed };
  }

  private async removeLiveKitParticipant(
    roomId: string,
    userId: string,
  ): Promise<boolean> {
    const client = this.createLiveKitClient();
    if (!client) return false;
    try {
      await client.removeParticipant(roomId, userId);
      return true;
    } catch (error) {
      this.logger.warn(
        `Could not remove banned participant from LiveKit room ${roomId}: ${this.errorMessage(error)}`,
      );
      return false;
    }
  }

  private async closeLiveKitRoom(roomId: string): Promise<boolean> {
    const client = this.createLiveKitClient();
    if (!client) return false;
    try {
      await client.deleteRoom(roomId);
      return true;
    } catch (error) {
      this.logger.warn(
        `Could not close LiveKit room ${roomId}: ${this.errorMessage(error)}`,
      );
      return false;
    }
  }

  private createLiveKitClient(): RoomServiceClient | null {
    const apiKey = process.env.LIVEKIT_API_KEY?.trim();
    const apiSecret = process.env.LIVEKIT_API_SECRET?.trim();
    const clientUrl = process.env.LIVEKIT_URL?.trim();
    if (!apiKey || !apiSecret || !clientUrl) {
      this.logger.warn('LiveKit moderation skipped because it is not configured');
      return null;
    }

    try {
      const parsedUrl = new URL(clientUrl);
      if (parsedUrl.protocol !== 'ws:' && parsedUrl.protocol !== 'wss:') {
        throw new Error('LIVEKIT_URL must use ws:// or wss://');
      }
      const serviceUrl = `${parsedUrl.protocol === 'wss:' ? 'https:' : 'http:'}//${parsedUrl.host}`;
      return new RoomServiceClient(serviceUrl, apiKey, apiSecret);
    } catch (error) {
      this.logger.warn(
        `LiveKit moderation is unavailable: ${this.errorMessage(error)}`,
      );
      return null;
    }
  }

  private errorMessage(error: unknown): string {
    return error instanceof Error ? error.message : 'unknown error';
  }
}
