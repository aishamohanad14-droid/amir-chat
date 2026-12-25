import { BadRequestException, Injectable } from '@nestjs/common';
import sharp, { type Sharp } from 'sharp';
import { PrismaService } from '../database/prisma.service.js';

@Injectable()
export class ProfilesService {
  constructor(private readonly prisma: PrismaService) {}

  me(userId: string) {
    return this.prisma.user
      .findUniqueOrThrow({
        where: { id: userId },
        select: {
          id: true,
          coinBalance: true,
          profile: {
            select: {
              handle: true,
              displayName: true,
              avatarUrl: true,
              bio: true,
            },
          },
        },
      })
      .then((user) => {
        if (!user.profile) {
          throw new Error(
            'Authenticated account is missing its public profile',
          );
        }
        return {
          id: user.id,
          ...user.profile,
          coinBalance: user.coinBalance,
        };
      });
  }

  async update(userId: string, input: { displayName?: string; bio?: string }) {
    await this.prisma.publicProfile.update({
      where: { id: userId },
      data: {
        ...(input.displayName ? { displayName: input.displayName.trim() } : {}),
        ...(input.bio !== undefined ? { bio: input.bio.trim() } : {}),
      },
    });
    return this.me(userId);
  }

  async avatar(userId: string, input: { data: string; mimeType?: string }) {
    const mimeType = input.mimeType ?? 'image/jpeg';
    if (
      typeof input.data !== 'string' ||
      input.data.length > 7_000_000 ||
      !/^image\/(jpeg|png|webp)$/.test(mimeType)
    ) {
      throw new BadRequestException('Unsupported image type');
    }
    const bytes = Buffer.from(input.data, 'base64');
    if (bytes.length < 10 || bytes.length > 5 * 1024 * 1024) {
      throw new BadRequestException('Image must be 10 bytes to 5 MB');
    }

    let image: Sharp;
    let format: 'jpeg' | 'png' | 'webp';
    try {
      image = sharp(bytes, { failOn: 'error', limitInputPixels: 25_000_000 });
      const metadata = await image.metadata();
      if (
        metadata.format !== 'jpeg' &&
        metadata.format !== 'png' &&
        metadata.format !== 'webp'
      ) {
        throw new BadRequestException('Unsupported image content');
      }
      format = metadata.format;
      const expectedMimeType = `image/${format}`;
      if (mimeType !== expectedMimeType) {
        throw new BadRequestException('Image content does not match its type');
      }
    } catch (error) {
      if (error instanceof BadRequestException) throw error;
      throw new BadRequestException('Image content is invalid');
    }

    let sanitizedBytes: Buffer;
    try {
      sanitizedBytes = await image.rotate().toFormat(format).toBuffer();
    } catch {
      throw new BadRequestException('Image could not be sanitized');
    }
    if (sanitizedBytes.length > 5 * 1024 * 1024) {
      throw new BadRequestException('Sanitized image must not exceed 5 MB');
    }

    const avatarUrl = `data:${mimeType};base64,${sanitizedBytes.toString('base64')}`;
    return this.prisma.withUserContext(userId, async () => {
      await this.prisma.publicProfile.update({
        where: { id: userId },
        data: { avatarUrl },
      });
      return this.me(userId);
    });
  }
}
