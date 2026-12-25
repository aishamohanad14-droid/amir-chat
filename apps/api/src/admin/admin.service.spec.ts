import { PrismaService } from '../database/prisma.service.js';
import { RoomsGateway } from '../rooms/rooms.gateway.js';
import { AdminService } from './admin.service.js';

describe('AdminService', () => {
  beforeEach(() => {
    vi.stubEnv('LIVEKIT_API_KEY', '');
    vi.stubEnv('LIVEKIT_API_SECRET', '');
    vi.stubEnv('LIVEKIT_URL', '');
  });

  afterEach(() => {
    vi.unstubAllEnvs();
  });

  it('returns counts from live database queries', async () => {
    const prisma = {
      user: { count: vi.fn().mockResolvedValue(7) },
      room: {
        count: vi.fn().mockResolvedValueOnce(4).mockResolvedValueOnce(2),
      },
    };
    const service = createService(prisma);

    await expect(service.overview()).resolves.toEqual({
      users: 7,
      rooms: 4,
      liveRooms: 2,
    });
    expect(prisma.user.count).toHaveBeenCalledOnce();
    expect(prisma.room.count).toHaveBeenNthCalledWith(1);
    expect(prisma.room.count).toHaveBeenNthCalledWith(2, {
      where: { isLive: true },
    });
  });

  it('limits user administration results to non-secret profile and account fields', async () => {
    const findMany = vi.fn().mockResolvedValue([]);
    const service = new AdminService({
      publicProfile: { findMany },
    } as unknown as PrismaService);

    await expect(service.users()).resolves.toEqual([]);
    expect(findMany).toHaveBeenCalledWith({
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
  });

  it('bans a USER atomically, revokes sessions, clears seats, and broadcasts', async () => {
    const transaction = {
      user: {
        findUnique: vi.fn().mockResolvedValue({
          id: 'target-user',
          role: 'USER',
          isBanned: false,
        }),
        update: vi.fn().mockResolvedValue({}),
      },
      session: { deleteMany: vi.fn().mockResolvedValue({ count: 2 }) },
      roomSeat: {
        findMany: vi.fn().mockResolvedValue([{ roomId: 'room-1' }]),
        deleteMany: vi.fn().mockResolvedValue({ count: 1 }),
      },
    };
    const prisma = createModerationPrisma(transaction);
    const gateway = {
      publishSeats: vi.fn(),
      publishUserBanned: vi.fn(),
    };
    const service = createService(prisma, gateway);

    await expect(
      service.setUserBanned('admin-user', 'target-user', true),
    ).resolves.toEqual({
      userId: 'target-user',
      banned: true,
      changed: true,
      liveKitEvicted: false,
    });

    expect(transaction.user.update).toHaveBeenCalledWith({
      where: { id: 'target-user' },
      data: { isBanned: true },
    });
    expect(transaction.session.deleteMany).toHaveBeenCalledWith({
      where: { userId: 'target-user' },
    });
    expect(transaction.roomSeat.deleteMany).toHaveBeenCalledWith({
      where: { userId: 'target-user' },
    });
    expect(gateway.publishUserBanned).toHaveBeenCalledWith(
      'target-user',
      ['room-1'],
    );
    expect(gateway.publishSeats).toHaveBeenCalledWith('room-1', []);
  });

  it('rejects administrators from banning their own account', async () => {
    const service = createService({});
    await expect(
      service.setUserBanned('admin-user', 'admin-user', true),
    ).rejects.toMatchObject({ status: 400 });
  });

  it('closes a live room and broadcasts the closed state', async () => {
    const transaction = {
      $queryRaw: vi.fn().mockResolvedValue([{ id: 'room-1' }]),
      room: {
        findUnique: vi.fn().mockResolvedValue({ id: 'room-1', isLive: true }),
        update: vi.fn().mockResolvedValue({}),
      },
      roomSeat: { deleteMany: vi.fn().mockResolvedValue({ count: 3 }) },
    };
    const prisma = createModerationPrisma(transaction);
    const gateway = {
      publishSeats: vi.fn(),
      publishRoomClosed: vi.fn(),
    };
    const service = createService(prisma, gateway);

    await expect(service.closeRoom('admin-user', 'room-1')).resolves.toEqual({
      roomId: 'room-1',
      closed: true,
      liveKitClosed: false,
    });
    expect(transaction.room.update).toHaveBeenCalledWith({
      where: { id: 'room-1' },
      data: { isLive: false },
    });
    expect(transaction.roomSeat.deleteMany).toHaveBeenCalledWith({
      where: { roomId: 'room-1' },
    });
    expect(gateway.publishSeats).toHaveBeenCalledWith('room-1', []);
    expect(gateway.publishRoomClosed).toHaveBeenCalledWith('room-1');
  });
});

function createService(
  prisma: object,
  gateway: object = {
    publishSeats: vi.fn(),
    publishUserBanned: vi.fn(),
    publishRoomClosed: vi.fn(),
  },
) {
  return new AdminService(
    prisma as PrismaService,
    gateway as RoomsGateway,
  );
}

function createModerationPrisma(transaction: object) {
  const prisma = {
    withAdminContext: vi.fn(
      (_adminId: string, operation: () => Promise<unknown>) => operation(),
    ),
    $transaction: vi.fn(
      (operation: (tx: object) => Promise<unknown>) => operation(transaction),
    ),
    roomSeat: {
      findMany: vi.fn().mockResolvedValue([]),
    },
  };
  return prisma;
}
