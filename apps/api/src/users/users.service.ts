import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../database/prisma.service.js';

@Injectable()
export class UsersService {
  constructor(private readonly prisma: PrismaService) {}

  async search(userId: string, rawQuery: string) {
    const query = rawQuery.trim();
    if (query.length < 2 || query.length > 64) {
      throw new BadRequestException(
        'Search query must contain 2-64 characters',
      );
    }
    const candidates = await this.prisma.publicProfile.findMany({
      where: {
        id: { not: userId },
        OR: [
          { id: query },
          { handle: { contains: query, mode: 'insensitive' } },
          { displayName: { contains: query, mode: 'insensitive' } },
        ],
      },
      select: {
        id: true,
        handle: true,
        displayName: true,
        avatarUrl: true,
        presence: { select: { isOnline: true, lastSeenAt: true } },
      },
      orderBy: { displayName: 'asc' },
      take: 30,
    });
    if (candidates.length === 0) return [];
    const candidateIds = candidates.map((profile) => profile.id);
    const blocks = await this.prisma.userBlock.findMany({
      where: {
        OR: [
          { ownerId: userId, targetUserId: { in: candidateIds } },
          { ownerId: { in: candidateIds }, targetUserId: userId },
        ],
      },
      select: { ownerId: true, targetUserId: true },
    });
    const blocked = new Set(
      blocks.flatMap((block) =>
        block.ownerId === userId ? [block.targetUserId] : [block.ownerId],
      ),
    );
    return candidates.filter((profile) => !blocked.has(profile.id));
  }

  listBlocks(userId: string) {
    return this.prisma.userBlock.findMany({
      where: { ownerId: userId },
      select: {
        id: true,
        targetUserId: true,
        roomId: true,
        createdAt: true,
        targetUser: {
          select: { id: true, handle: true, displayName: true },
        },
        room: { select: { id: true, title: true } },
      },
      orderBy: { createdAt: 'desc' },
    });
  }

  async blockUser(userId: string, targetUserId: string) {
    const targetId = targetUserId.trim();
    if (!targetId || targetId === userId) {
      throw new BadRequestException('A user cannot block themselves');
    }
    const exists = await this.prisma.publicProfile.findUnique({
      where: { id: targetId },
      select: { id: true },
    });
    if (!exists) throw new NotFoundException('User not found');

    await this.prisma.$transaction(async (transaction) => {
      await transaction.userBlock.createMany({
        data: { ownerId: userId, targetUserId: targetId },
        skipDuplicates: true,
      });
      await transaction.friendship.deleteMany({
        where: {
          OR: [
            { userAId: userId, userBId: targetId },
            { userAId: targetId, userBId: userId },
          ],
        },
      });
    });
    return { blocked: true, userId: targetId };
  }

  async unblockUser(userId: string, targetUserId: string) {
    const result = await this.prisma.userBlock.deleteMany({
      where: { ownerId: userId, targetUserId },
    });
    return { unblocked: result.count > 0 };
  }

  async blockRoom(userId: string, roomId: string) {
    const room = await this.prisma.room.findUnique({
      where: { id: roomId },
      select: { id: true },
    });
    if (!room) throw new NotFoundException('Room not found');
    await this.prisma.userBlock.createMany({
      data: { ownerId: userId, roomId },
      skipDuplicates: true,
    });
    return { blocked: true, roomId };
  }

  async unblockRoom(userId: string, roomId: string) {
    const result = await this.prisma.userBlock.deleteMany({
      where: { ownerId: userId, roomId },
    });
    return { unblocked: result.count > 0 };
  }
}
