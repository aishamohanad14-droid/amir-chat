import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../database/prisma.service.js';

@Injectable()
export class FriendsService {
  constructor(private readonly prisma: PrismaService) {}

  async list(userId: string) {
    const relations = await this.prisma.friendship.findMany({
      where: { OR: [{ userAId: userId }, { userBId: userId }] },
      include: {
        userA: {
          select: {
            id: true,
            handle: true,
            displayName: true,
            avatarUrl: true,
            presence: { select: { isOnline: true, lastSeenAt: true } },
          },
        },
        userB: {
          select: {
            id: true,
            handle: true,
            displayName: true,
            avatarUrl: true,
            presence: { select: { isOnline: true, lastSeenAt: true } },
          },
        },
      },
      orderBy: { createdAt: 'desc' },
      take: 100,
    });
    return {
      items: relations.map((relation) =>
        relation.userAId === userId ? relation.userB : relation.userA,
      ),
      limit: 100,
    };
  }

  requests(userId: string) {
    return this.prisma.friendRequest.findMany({
      where: { receiverId: userId, status: 'PENDING' },
      include: {
        sender: {
          select: {
            id: true,
            handle: true,
            displayName: true,
            avatarUrl: true,
            presence: { select: { isOnline: true, lastSeenAt: true } },
          },
        },
      },
      orderBy: { createdAt: 'desc' },
      take: 100,
    });
  }

  async sendRequest(userId: string, targetUserId: string) {
    const target = targetUserId.trim();
    if (!target || target === userId) {
      throw new BadRequestException('A user cannot add themselves');
    }
    const profile = await this.prisma.publicProfile.findUnique({
      where: { id: target },
      select: { id: true },
    });
    if (!profile) throw new NotFoundException('User not found');
    await this.assertNotBlocked(userId, target);
    const pair = this.orderPair(userId, target);
    const friendship = await this.prisma.friendship.findUnique({
      where: { userAId_userBId: pair },
    });
    if (friendship) throw new ConflictException('Users are already friends');

    const incoming = await this.prisma.friendRequest.findFirst({
      where: {
        senderId: target,
        receiverId: userId,
        status: 'PENDING',
      },
      select: { id: true },
    });
    if (incoming) {
      return this.acceptRequest(userId, incoming.id);
    }

    const existing = await this.prisma.friendRequest.findFirst({
      where: {
        senderId: userId,
        receiverId: target,
        status: 'PENDING',
      },
      select: { id: true },
    });
    if (existing) return { requestId: existing.id, status: 'PENDING' };

    const request = await this.prisma.$transaction(async (transaction) => {
      const created = await transaction.friendRequest.create({
        data: { senderId: userId, receiverId: target },
      });
      await transaction.appNotification.create({
        data: {
          recipientId: target,
          actorId: userId,
          type: 'FRIEND_REQUEST',
          title: 'Friend request',
          body: 'You received a new friend request.',
          metadata: { friendRequestId: created.id },
        },
      });
      return created;
    });
    return { requestId: request.id, status: request.status };
  }

  async acceptRequest(userId: string, requestId: string) {
    return this.prisma.$transaction(async (transaction) => {
      const request = await transaction.friendRequest.findUnique({
        where: { id: requestId },
      });
      if (!request || request.receiverId !== userId) {
        throw new NotFoundException('Friend request not found');
      }
      if (request.status !== 'PENDING') {
        throw new ConflictException('Friend request is no longer pending');
      }
      await this.assertNotBlocked(userId, request.senderId);
      const pair = this.orderPair(userId, request.senderId);
      await transaction.friendship.createMany({
        data: pair,
        skipDuplicates: true,
      });
      await transaction.friendRequest.update({
        where: { id: requestId },
        data: { status: 'ACCEPTED' },
      });
      await transaction.appNotification.create({
        data: {
          recipientId: request.senderId,
          actorId: userId,
          type: 'FRIEND_REQUEST_ACCEPTED',
          title: 'Friend request accepted',
          body: 'Your friend request was accepted.',
          metadata: { friendRequestId: request.id },
        },
      });
      return { accepted: true, userId: request.senderId };
    });
  }

  async declineRequest(userId: string, requestId: string) {
    const result = await this.prisma.friendRequest.updateMany({
      where: { id: requestId, receiverId: userId, status: 'PENDING' },
      data: { status: 'DECLINED' },
    });
    if (result.count === 0) {
      throw new NotFoundException('Pending friend request not found');
    }
    return { declined: true };
  }

  async remove(userId: string, friendId: string) {
    const pair = this.orderPair(userId, friendId);
    const result = await this.prisma.friendship.deleteMany({
      where: { userAId: pair.userAId, userBId: pair.userBId },
    });
    return { removed: result.count > 0 };
  }

  private async assertNotBlocked(firstUserId: string, secondUserId: string) {
    const block = await this.prisma.userBlock.findFirst({
      where: {
        OR: [
          { ownerId: firstUserId, targetUserId: secondUserId },
          { ownerId: secondUserId, targetUserId: firstUserId },
        ],
      },
      select: { id: true },
    });
    if (block) throw new ConflictException('A user has blocked the other');
  }

  private orderPair(first: string, second: string) {
    return first < second
      ? { userAId: first, userBId: second }
      : { userAId: second, userBId: first };
  }
}
