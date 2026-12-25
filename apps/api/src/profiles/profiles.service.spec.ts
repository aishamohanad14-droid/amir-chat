import { BadRequestException } from '@nestjs/common';
import sharp from 'sharp';
import { PrismaService } from '../database/prisma.service.js';
import { ProfilesService } from './profiles.service.js';

describe('ProfilesService.avatar', () => {
  function createService() {
    const prisma = {
      withUserContext: vi.fn(
        (_userId: string, operation: () => Promise<unknown>) => operation(),
      ),
      user: {
        findUniqueOrThrow: vi.fn().mockResolvedValue({
          id: 'user-1',
          coinBalance: 100,
          profile: {
            handle: '@amir',
            displayName: 'Amir',
            avatarUrl: null,
            bio: '',
          },
        }),
      },
      publicProfile: {
        update: vi.fn().mockResolvedValue({ id: 'user-1' }),
      },
    };
    return {
      service: new ProfilesService(prisma as unknown as PrismaService),
      prisma,
    };
  }

  it('checks the actual image format and strips metadata before storing', async () => {
    const { service, prisma } = createService();
    const source = await sharp({
      create: {
        width: 8,
        height: 8,
        channels: 3,
        background: { r: 120, g: 40, b: 200 },
      },
    })
      .jpeg()
      .withExif({ IFD0: { ImageDescription: 'private metadata' } })
      .toBuffer();

    await service.avatar('user-1', {
      data: source.toString('base64'),
      mimeType: 'image/jpeg',
    });

    const dataUrl = prisma.publicProfile.update.mock.calls[0][0].data.avatarUrl;
    expect(dataUrl).toMatch(/^data:image\/jpeg;base64,/);
    const sanitized = Buffer.from(dataUrl.split(',')[1], 'base64');
    const metadata = await sharp(sanitized).metadata();
    expect(metadata.format).toBe('jpeg');
    expect(metadata.exif).toBeUndefined();
  });

  it('rejects a declared MIME type that does not match the decoded image', async () => {
    const { service, prisma } = createService();
    const jpeg = await sharp({
      create: {
        width: 2,
        height: 2,
        channels: 3,
        background: { r: 0, g: 0, b: 0 },
      },
    })
      .jpeg()
      .toBuffer();

    await expect(
      service.avatar('user-1', {
        data: jpeg.toString('base64'),
        mimeType: 'image/png',
      }),
    ).rejects.toBeInstanceOf(BadRequestException);
    expect(prisma.publicProfile.update).not.toHaveBeenCalled();
  });
});
