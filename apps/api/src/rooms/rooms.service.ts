import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
  ServiceUnavailableException,
} from '@nestjs/common';
import { Prisma } from '@prisma/client';
import {
  AccessToken,
  RoomServiceClient,
  TrackSource,
} from 'livekit-server-sdk';
import { PrismaService } from '../database/prisma.service.js';

@Injectable()
export class RoomsService {
  constructor(private readonly prisma: PrismaService) {}

  async list(userId: string, category?: string) {
    const blocks = await this.prisma.userBlock.findMany({
      where: {
        OR: [
          { ownerId: userId, roomId: { not: null } },
          { targetUserId: userId },
        ],
      },
      select: { roomId: true, ownerId: true },
    });
    const blockedRoomIds = blocks.flatMap((block) =>
      block.ownerId === userId && block.roomId ? [block.roomId] : [],
    );
    const blockedHostIds = blocks
      .filter((block) => block.ownerId !== userId)
      .map((block) => block.ownerId);
    return this.prisma.room.findMany({
      where: {
        isLive: true,
        id: { notIn: blockedRoomIds },
        hostId: { notIn: blockedHostIds },
        ...(category && category !== 'all' ? { category } : {}),
      },
      include: {
        host: {
          select: {
            id: true,
            handle: true,
            displayName: true,
            avatarUrl: true,
          },
        },
        _count: { select: { seats: true } },
      },
      orderBy: { createdAt: 'desc' },
    });
  }

  async get(id: string) {
    const room = await this.prisma.room.findUnique({
      where: { id },
      include: {
        host: {
          select: {
            id: true,
            handle: true,
            displayName: true,
            avatarUrl: true,
          },
        },
        _count: { select: { seats: true } },
      },
    });
    if (!room) {
      throw new NotFoundException('Room not found');
    }
    return room;
  }

  create(
    hostId: string,
    input: {
      title: string;
      description?: string;
      category?: string;
      coverUrl?: string;
      imageUrl?: string;
    },
  ) {
    return this.prisma.room.create({
      data: {
        title: input.title.trim(),
        description: input.description?.trim() ?? '',
        category: input.category?.trim() || 'talk',
        coverUrl: input.coverUrl,
        imageUrl: input.imageUrl,
        hostId,
      },
      include: {
        host: {
          select: {
            id: true,
            handle: true,
            displayName: true,
            avatarUrl: true,
          },
        },
      },
    });
  }

  async update(
    hostId: string,
    id: string,
    input: {
      title?: string;
      description?: string;
      category?: string;
      coverUrl?: string;
      imageUrl?: string;
      isLive?: boolean;
    },
  ) {
    const room = await this.prisma.room.findUnique({
      where: { id },
      select: { hostId: true },
    });
    if (!room) {
      throw new NotFoundException('Room not found');
    }
    if (room.hostId !== hostId) {
      throw new ForbiddenException('Only the room host can update it');
    }
    return this.prisma.room.update({
      where: { id },
      data: {
        ...(input.title ? { title: input.title.trim() } : {}),
        ...(input.description !== undefined
          ? { description: input.description.trim() }
          : {}),
        ...(input.category ? { category: input.category.trim() } : {}),
        ...(input.coverUrl !== undefined ? { coverUrl: input.coverUrl } : {}),
        ...(input.imageUrl !== undefined ? { imageUrl: input.imageUrl } : {}),
        ...(input.isLive !== undefined ? { isLive: input.isLive } : {}),
      },
      include: {
        host: {
          select: {
            id: true,
            handle: true,
            displayName: true,
            avatarUrl: true,
          },
        },
      },
    });
  }

  async assertCanJoin(userId: string, roomId: string): Promise<void> {
    await this.prisma.withUserContext(userId, async () => {
      await this.assertNotPlatformBanned(userId);
      await this.requireLiveRoom(roomId);
      await this.assertNotBanned(userId, roomId);
    });
  }

  async listSeats(roomId: string) {
    const room = await this.prisma.room.findUnique({
      where: { id: roomId },
      select: { id: true },
    });
    if (!room) throw new NotFoundException('Room not found');
    return this.prisma.roomSeat.findMany({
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
    });
  }

  async joinSeat(userId: string, roomId: string, seatIndex: number) {
    try {
      return await this.prisma.$transaction(async (transaction) => {
        await this.lockRoom(transaction, roomId);
        const room = await transaction.room.findUnique({
          where: { id: roomId },
          select: { id: true, isLive: true, seatCount: true },
        });
        if (!room) throw new NotFoundException('Room not found');
        if (!room.isLive) throw new ForbiddenException('Room is not live');
        await this.assertNotPlatformBanned(userId, transaction);
        if (
          !Number.isInteger(seatIndex) ||
          seatIndex < 0 ||
          seatIndex >= room.seatCount
        ) {
          throw new BadRequestException('Seat index is outside this room');
        }
        const ban = await transaction.roomBan.findUnique({
          where: { roomId_userId: { roomId, userId } },
          select: { roomId: true },
        });
        if (ban) throw new ForbiddenException('You are banned from this room');

        const existing = await transaction.roomSeat.findUnique({
          where: { roomId_userId: { roomId, userId } },
        });
        if (existing) {
          if (existing.seatIndex === seatIndex) return existing;
        }
        const target = await transaction.roomSeat.findUnique({
          where: { roomId_seatIndex: { roomId, seatIndex } },
        });
        if (target && target.userId !== userId) {
          throw new ConflictException('The seat is already occupied');
        }
        if (existing) {
          await transaction.roomSeat.delete({
            where: {
              roomId_seatIndex: {
                roomId,
                seatIndex: existing.seatIndex,
              },
            },
          });
        }
        return transaction.roomSeat.create({
          data: {
            roomId,
            seatIndex,
            userId,
            isMuted: existing?.isMuted ?? false,
          },
        });
      });
    } catch (error) {
      if (
        error instanceof Prisma.PrismaClientKnownRequestError &&
        (error.code === 'P2002' || error.code === 'P2034')
      ) {
        throw new ConflictException('The seat is already occupied');
      }
      throw error;
    }
  }

  async leaveSeat(userId: string, roomId: string) {
    return this.prisma.$transaction(async (transaction) => {
      await this.lockRoom(transaction, roomId);
      const seat = await transaction.roomSeat.findUnique({
        where: { roomId_userId: { roomId, userId } },
      });
      if (!seat) return { left: false };

      await transaction.roomSeat.delete({
        where: {
          roomId_seatIndex: { roomId, seatIndex: seat.seatIndex },
        },
      });
      await this.revokeActiveParticipant(roomId, userId);
      return { left: true };
    });
  }

  async setSeatMuted(userId: string, roomId: string, muted: boolean) {
    return this.prisma.$transaction(async (transaction) => {
      await this.lockRoom(transaction, roomId);
      const seat = await transaction.roomSeat.findUnique({
        where: { roomId_userId: { roomId, userId } },
      });
      if (!seat) {
        throw new ForbiddenException(
          'Take a seat before changing microphone state',
        );
      }
      if (seat.isMuted === muted) return seat;

      const updated = await transaction.roomSeat.update({
        where: {
          roomId_seatIndex: { roomId, seatIndex: seat.seatIndex },
        },
        data: { isMuted: muted },
      });
      await this.revokeActiveParticipant(roomId, userId);
      return updated;
    });
  }

  async banUser(
    hostId: string,
    roomId: string,
    userId: string,
    reason?: string,
  ) {
    if (hostId === userId) {
      throw new BadRequestException('A room host cannot ban themselves');
    }
    const profile = await this.prisma.publicProfile.findUnique({
      where: { id: userId },
      select: { id: true },
    });
    if (!profile) throw new NotFoundException('Participant not found');

    return this.prisma.$transaction(async (transaction) => {
      await this.lockRoom(transaction, roomId);
      const room = await transaction.room.findUnique({
        where: { id: roomId },
        select: { hostId: true },
      });
      if (!room) throw new NotFoundException('Room not found');
      if (room.hostId !== hostId) {
        throw new ForbiddenException('Only the room host can ban participants');
      }
      await transaction.roomBan.create({
        data: { roomId, userId, reason: reason?.trim() || null },
      });
      const seat = await transaction.roomSeat.findUnique({
        where: { roomId_userId: { roomId, userId } },
        select: { seatIndex: true },
      });
      if (seat) {
        await transaction.roomSeat.delete({
          where: {
            roomId_seatIndex: { roomId, seatIndex: seat.seatIndex },
          },
        });
      }
      await this.revokeActiveParticipant(roomId, userId);
      return { banned: true };
    });
  }

  async unbanUser(hostId: string, roomId: string, userId: string) {
    const room = await this.prisma.room.findUnique({
      where: { id: roomId },
      select: { hostId: true },
    });
    if (!room) throw new NotFoundException('Room not found');
    if (room.hostId !== hostId) {
      throw new ForbiddenException('Only the room host can unban participants');
    }
    const result = await this.prisma.roomBan.deleteMany({
      where: { roomId, userId },
    });
    return { unbanned: result.count > 0 };
  }

  async voiceToken(userId: string, roomId: string) {
    return this.prisma.$transaction(async (transaction) => {
      await this.lockRoom(transaction, roomId);
      const room = await transaction.room.findUnique({
        where: { id: roomId },
        select: { id: true, isLive: true },
      });
      if (!room) throw new NotFoundException('Room not found');
      if (!room.isLive) throw new ForbiddenException('Room is not live');
      await this.assertNotPlatformBanned(userId, transaction);
      await this.assertNotBanned(userId, roomId);
      const profile = await transaction.publicProfile.findUnique({
        where: { id: userId },
        select: { displayName: true },
      });
      if (!profile) throw new NotFoundException('User profile not found');

      const seat = await transaction.roomSeat.findUnique({
        where: { roomId_userId: { roomId, userId } },
        select: { seatIndex: true, isMuted: true },
      });
      const canPublish = seat !== null && !seat.isMuted;
      const config = this.getLiveKitConfig();
      const accessToken = new AccessToken(config.apiKey, config.apiSecret, {
        identity: userId,
        name: profile.displayName,
        ttl: '60s',
      });
      accessToken.addGrant({
        roomJoin: true,
        room: room.id,
        canPublish,
        canPublishSources: canPublish ? [TrackSource.MICROPHONE] : [],
        canSubscribe: true,
        canPublishData: false,
      });
      return {
        url: config.clientUrl,
        token: await accessToken.toJwt(),
        roomName: room.id,
        canPublish,
        seatIndex: seat?.seatIndex ?? null,
        isMuted: seat?.isMuted ?? false,
      };
    });
  }

  private async requireLiveRoom(roomId: string) {
    const room = await this.prisma.room.findUnique({
      where: { id: roomId },
      select: { id: true, isLive: true, seatCount: true },
    });
    if (!room) throw new NotFoundException('Room not found');
    if (!room.isLive) throw new ForbiddenException('Room is not live');
    return room;
  }

  private async assertNotBanned(userId: string, roomId: string) {
    const ban = await this.prisma.roomBan.findUnique({
      where: { roomId_userId: { roomId, userId } },
      select: { roomId: true },
    });
    if (ban) throw new ForbiddenException('You are banned from this room');
    const room = await this.prisma.room.findUnique({
      where: { id: roomId },
      select: { hostId: true },
    });
    if (!room) throw new NotFoundException('Room not found');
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

  private async assertNotPlatformBanned(
    userId: string,
    transaction?: Prisma.TransactionClient,
  ) {
    const user = await (transaction ?? this.prisma).user.findUnique({
      where: { id: userId },
      select: { isBanned: true },
    });
    if (!user || user.isBanned) {
      throw new ForbiddenException('This account is unavailable');
    }
  }

  private async lockRoom(
    transaction: Prisma.TransactionClient,
    roomId: string,
  ): Promise<void> {
    // Row locking also applies Room's UPDATE RLS policy, which hides live rooms from participants.
    await transaction.$queryRaw`
      WITH room_lock AS MATERIALIZED (
        SELECT pg_advisory_xact_lock(hashtextextended(${'room-seat:' + roomId}, 0))
      )
      SELECT 1 AS locked FROM room_lock
    `;
    const room = await transaction.room.findUnique({
      where: { id: roomId },
      select: { id: true },
    });
    if (!room) throw new NotFoundException('Room not found');
  }

  private getLiveKitConfig() {
    const apiKey = process.env.LIVEKIT_API_KEY?.trim();
    const apiSecret = process.env.LIVEKIT_API_SECRET?.trim();
    const clientUrl = process.env.LIVEKIT_URL?.trim();
    if (!apiKey || !apiSecret || !clientUrl) {
      throw new ServiceUnavailableException(
        'LiveKit is not configured on this server',
      );
    }

    let parsedUrl: URL;
    try {
      parsedUrl = new URL(clientUrl);
    } catch {
      throw new ServiceUnavailableException(
        'LiveKit URL is not a valid WebSocket URL',
      );
    }
    if (parsedUrl.protocol !== 'ws:' && parsedUrl.protocol !== 'wss:') {
      throw new ServiceUnavailableException(
        'LiveKit URL must use ws:// or wss://',
      );
    }
    return { apiKey, apiSecret, clientUrl };
  }

  private async revokeActiveParticipant(roomId: string, userId: string) {
    const config = this.getOptionalLiveKitConfig();
    if (!config) return;

    try {
      const client = new RoomServiceClient(
        config.serviceUrl,
        config.apiKey,
        config.apiSecret,
      );
      const participants = await client.listParticipants(roomId);
      if (participants.some((participant) => participant.identity === userId)) {
        await client.removeParticipant(roomId, userId, {
          revokeTokenTs: BigInt(Math.floor(Date.now() / 1000)),
        });
      }
    } catch (error) {
      throw new ServiceUnavailableException(
        'LiveKit could not apply the microphone permission change',
        { cause: error },
      );
    }
  }

  private getOptionalLiveKitConfig() {
    const apiKey = process.env.LIVEKIT_API_KEY?.trim();
    const apiSecret = process.env.LIVEKIT_API_SECRET?.trim();
    const clientUrl = process.env.LIVEKIT_URL?.trim();
    if (!apiKey && !apiSecret && !clientUrl) return null;
    if (!apiKey || !apiSecret || !clientUrl) {
      throw new ServiceUnavailableException(
        'LiveKit is partially configured on this server',
      );
    }

    try {
      const parsedUrl = new URL(clientUrl);
      if (parsedUrl.protocol !== 'ws:' && parsedUrl.protocol !== 'wss:') {
        throw new ServiceUnavailableException(
          'LiveKit URL must use ws:// or wss://',
        );
      }
      const serviceUrl = `${parsedUrl.protocol === 'wss:' ? 'https:' : 'http:'}//${parsedUrl.host}`;
      return { apiKey, apiSecret, serviceUrl };
    } catch (error) {
      if (error instanceof ServiceUnavailableException) throw error;
      throw new ServiceUnavailableException(
        'LiveKit URL is not a valid WebSocket URL',
        { cause: error },
      );
    }
  }
}
