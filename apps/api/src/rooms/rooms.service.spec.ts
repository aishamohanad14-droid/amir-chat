import {
  ConflictException,
  ForbiddenException,
  NotFoundException,
  ServiceUnavailableException,
} from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { PrismaService } from '../database/prisma.service.js';
import { RoomsService } from './rooms.service.js';

describe('RoomsService voice permissions', () => {
  afterEach(() => {
    vi.unstubAllEnvs();
  });

  it('refuses to issue a voice token for a room that is no longer live', async () => {
    const prisma = createVoiceTokenPrisma({ seat: null });
    prisma.room.findUnique.mockResolvedValue({
      id: 'room-1',
      isLive: false,
      seatCount: 15,
    });
    const service = new RoomsService(prisma as unknown as PrismaService);

    await expect(
      service.voiceToken('guest-1', 'room-1'),
    ).rejects.toBeInstanceOf(ForbiddenException);
  });

  it('grants microphone publishing only to an unmuted seat holder', async () => {
    vi.stubEnv('LIVEKIT_API_KEY', 'devkey');
    vi.stubEnv('LIVEKIT_API_SECRET', 'secret');
    vi.stubEnv('LIVEKIT_URL', 'wss://amir-example.livekit.cloud');
    const prisma = createVoiceTokenPrisma({
      seat: { seatIndex: 2, isMuted: false },
    });

    const token = await new RoomsService(
      prisma as unknown as PrismaService,
    ).voiceToken('speaker-1', 'room-1');
    const claims = decodeTokenClaims(token.token);

    expect(token.url).toBe('wss://amir-example.livekit.cloud');
    expect(token.canPublish).toBe(true);
    expect(claims.video.canPublish).toBe(true);
    expect(claims.video.canPublishSources).toEqual(['microphone']);
    expect(claims.video.canSubscribe).toBe(true);
  });

  it('issues a subscribe-only token for a listener', async () => {
    vi.stubEnv('LIVEKIT_API_KEY', 'devkey');
    vi.stubEnv('LIVEKIT_API_SECRET', 'secret');
    vi.stubEnv('LIVEKIT_URL', 'ws://localhost:7880');
    const prisma = createVoiceTokenPrisma({ seat: null });

    const token = await new RoomsService(
      prisma as unknown as PrismaService,
    ).voiceToken('listener-1', 'room-1');
    const claims = decodeTokenClaims(token.token);

    expect(token.canPublish).toBe(false);
    expect(claims.video.canPublish).toBe(false);
    expect(claims.video.canPublishSources).toEqual([]);
    expect(claims.video.canSubscribe).toBe(true);
  });

  it('rejects a banned user before issuing a voice token', async () => {
    vi.stubEnv('LIVEKIT_API_KEY', 'devkey');
    vi.stubEnv('LIVEKIT_API_SECRET', 'secret');
    vi.stubEnv('LIVEKIT_URL', 'ws://localhost:7880');
    const prisma = createVoiceTokenPrisma({
      seat: null,
      ban: { roomId: 'room-1' },
    });

    await expect(
      new RoomsService(prisma as unknown as PrismaService).voiceToken(
        'banned-1',
        'room-1',
      ),
    ).rejects.toBeInstanceOf(ForbiddenException);
  });

  it('returns not found when the room is not visible after taking its lock', async () => {
    const prisma = createVoiceTokenPrisma({ seat: null });
    prisma.room.findUnique.mockResolvedValueOnce(null);

    await expect(
      new RoomsService(prisma as unknown as PrismaService).voiceToken(
        'listener-1',
        'missing-room',
      ),
    ).rejects.toBeInstanceOf(NotFoundException);
    expect(prisma.$queryRaw).toHaveBeenCalledOnce();
  });

  it('fails closed when LiveKit is not configured', async () => {
    vi.stubEnv('LIVEKIT_API_KEY', '');
    vi.stubEnv('LIVEKIT_API_SECRET', '');
    vi.stubEnv('LIVEKIT_URL', '');
    const prisma = createVoiceTokenPrisma({ seat: null });

    await expect(
      new RoomsService(prisma as unknown as PrismaService).voiceToken(
        'listener-1',
        'room-1',
      ),
    ).rejects.toBeInstanceOf(ServiceUnavailableException);
  });

  it('rejects a concurrent attempt to claim an occupied seat', async () => {
    const transaction = {
      $queryRaw: vi.fn().mockResolvedValue([{ id: 'room-1' }]),
      room: {
        findUnique: vi.fn().mockResolvedValue({
          id: 'room-1',
          isLive: true,
          seatCount: 15,
          hostId: 'host-1',
        }),
      },
      user: {
        findUnique: vi.fn().mockResolvedValue({ isBanned: false }),
      },
      roomBan: { findUnique: vi.fn().mockResolvedValue(null) },
      roomSeat: {
        findUnique: vi.fn().mockResolvedValue(null),
        create: vi.fn().mockRejectedValue(
          new Prisma.PrismaClientKnownRequestError('Unique conflict', {
            code: 'P2002',
            clientVersion: '7.10.1',
          }),
        ),
      },
    };
    const prisma = {
      $transaction: vi.fn(
        (operation: (tx: typeof transaction) => Promise<unknown>) =>
          operation(transaction),
      ),
    };

    await expect(
      new RoomsService(prisma as unknown as PrismaService).joinSeat(
        'guest-1',
        'room-1',
        3,
      ),
    ).rejects.toBeInstanceOf(ConflictException);
  });

  it('moves an existing seat holder to a free seat atomically', async () => {
    const existing = {
      roomId: 'room-1',
      seatIndex: 2,
      userId: 'guest-1',
      isMuted: true,
    };
    const transaction = {
      $queryRaw: vi.fn().mockResolvedValue([{ id: 'room-1' }]),
      room: {
        findUnique: vi.fn().mockResolvedValue({
          id: 'room-1',
          isLive: true,
          seatCount: 15,
          hostId: 'host-1',
        }),
      },
      userBlock: { findFirst: vi.fn().mockResolvedValue(null) },
      user: {
        findUnique: vi.fn().mockResolvedValue({ isBanned: false }),
      },
      roomBan: { findUnique: vi.fn().mockResolvedValue(null) },
      roomSeat: {
        findUnique: vi.fn(({ where }: { where: Record<string, unknown> }) =>
          'roomId_userId' in where ? existing : null,
        ),
        delete: vi.fn().mockResolvedValue(existing),
        create: vi.fn().mockResolvedValue({
          roomId: 'room-1',
          seatIndex: 5,
          userId: 'guest-1',
          isMuted: false,
        }),
      },
    };
    const prisma = {
      $transaction: vi.fn(
        (operation: (tx: typeof transaction) => Promise<unknown>) =>
          operation(transaction),
      ),
    };

    await expect(
      new RoomsService(prisma as unknown as PrismaService).joinSeat(
        'guest-1',
        'room-1',
        5,
      ),
    ).resolves.toMatchObject({ seatIndex: 5, userId: 'guest-1' });
    expect(transaction.roomSeat.delete).toHaveBeenCalledWith({
      where: { roomId_seatIndex: { roomId: 'room-1', seatIndex: 2 } },
    });
    expect(transaction.roomSeat.create).toHaveBeenCalledWith({
      data: {
        roomId: 'room-1',
        seatIndex: 5,
        userId: 'guest-1',
        isMuted: true,
      },
    });
  });
});

function createVoiceTokenPrisma({
  seat,
  ban = null,
}: {
  seat: { seatIndex: number; isMuted: boolean } | null;
  ban?: { roomId: string } | null;
}) {
  const prisma = {
    $queryRaw: vi.fn().mockResolvedValue([{ id: 'room-1' }]),
    room: {
      findUnique: vi.fn().mockResolvedValue({
        id: 'room-1',
        isLive: true,
        seatCount: 15,
        hostId: 'host-1',
      }),
    },
    roomBan: { findUnique: vi.fn().mockResolvedValue(ban) },
    userBlock: { findFirst: vi.fn().mockResolvedValue(null) },
    publicProfile: {
      findUnique: vi.fn().mockResolvedValue({ displayName: 'Test User' }),
    },
    user: {
      findUnique: vi.fn().mockResolvedValue({ isBanned: false }),
    },
    roomSeat: { findUnique: vi.fn().mockResolvedValue(seat) },
  };
  const transaction = {
    $queryRaw: prisma.$queryRaw,
    room: prisma.room,
    roomBan: prisma.roomBan,
    userBlock: prisma.userBlock,
    user: prisma.user,
    publicProfile: prisma.publicProfile,
    roomSeat: prisma.roomSeat,
  };
  return {
    ...prisma,
    $transaction: vi.fn(
      (operation: (tx: typeof transaction) => Promise<unknown>) =>
        operation(transaction),
    ),
  };
}

function decodeTokenClaims(token: string): {
  video: {
    canPublish: boolean;
    canPublishSources: string[];
    canSubscribe: boolean;
  };
} {
  const payload = token.split('.')[1];
  if (!payload) throw new Error('Malformed LiveKit access token');
  return JSON.parse(Buffer.from(payload, 'base64url').toString('utf8')) as {
    video: {
      canPublish: boolean;
      canPublishSources: string[];
      canSubscribe: boolean;
    };
  };
}
