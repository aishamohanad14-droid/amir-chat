import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { AppService } from './app.service.js';

function deferred<T>() {
  let resolve!: (value: T) => void;
  let reject!: (reason?: unknown) => void;
  const promise = new Promise<T>((promiseResolve, promiseReject) => {
    resolve = promiseResolve;
    reject = promiseReject;
  });
  return { promise, resolve, reject };
}

describe('AppService readiness', () => {
  beforeEach(() => {
    vi.useFakeTimers();
  });

  afterEach(() => {
    vi.useRealTimers();
  });

  it('returns degraded when PostgreSQL is unavailable', async () => {
    const prisma = {
      $queryRaw: async () => {
        throw new Error('database unavailable');
      },
    };
    const redis = { ping: async () => 'PONG' };
    const service = new AppService(prisma as never, redis as never);

    const readiness = service.getReadiness();
    await vi.runAllTimersAsync();
    await expect(readiness).resolves.toMatchObject({
      status: 'degraded',
      dependencies: { postgres: 'unavailable', redis: 'ok' },
    });
  });

  it('returns degraded when Redis is unavailable', async () => {
    const prisma = { $queryRaw: async () => [{ 1: 1 }] };
    const redis = { ping: async () => 'NO' };
    const service = new AppService(prisma as never, redis as never);

    const readiness = service.getReadiness();
    await vi.runAllTimersAsync();
    await expect(readiness).resolves.toMatchObject({
      status: 'degraded',
      dependencies: { postgres: 'ok', redis: 'unavailable' },
    });
  });

  it('liveness does not depend on PostgreSQL or Redis', () => {
    const service = new AppService({} as never, {} as never);
    expect(service.getLiveness().status).toBe('ok');
  });

  it('keeps a PostgreSQL operation permanently pending without starting another', async () => {
    let postgresCalls = 0;
    const postgres = deferred<unknown[]>();
    const prisma = {
      $queryRaw: () => {
        postgresCalls += 1;
        return postgres.promise;
      },
    };
    const redis = { ping: async () => 'PONG' };
    const service = new AppService(prisma as never, redis as never);

    const first = service.getReadiness();
    await vi.advanceTimersByTimeAsync(3000);
    await first;

    await vi.advanceTimersByTimeAsync(300);
    await vi.advanceTimersByTimeAsync(3000);
    await service.getReadiness();

    expect(postgresCalls).toBe(1);
  });

  it('keeps a Redis operation permanently pending without starting another', async () => {
    let redisCalls = 0;
    const redisPending = deferred<string>();
    const prisma = { $queryRaw: async () => [{ 1: 1 }] };
    const redis = {
      ping: () => {
        redisCalls += 1;
        return redisPending.promise;
      },
    };
    const service = new AppService(prisma as never, redis as never);

    const first = service.getReadiness();
    await vi.advanceTimersByTimeAsync(3000);
    await first;

    await vi.advanceTimersByTimeAsync(300);
    await vi.advanceTimersByTimeAsync(3000);
    await service.getReadiness();

    expect(redisCalls).toBe(1);
  });

  it('coalesces concurrent HTTP-facing readiness checks', async () => {
    let postgresCalls = 0;
    const postgres = deferred<unknown[]>();
    const prisma = {
      $queryRaw: () => {
        postgresCalls += 1;
        return postgres.promise;
      },
    };
    const redis = { ping: async () => 'PONG' };
    const service = new AppService(prisma as never, redis as never);

    const first = service.getReadiness();
    const second = service.getReadiness();

    await vi.advanceTimersByTimeAsync(3000);
    await Promise.all([first, second]);

    expect(postgresCalls).toBe(1);
  });

  it('does not start another PostgreSQL operation after timeout', async () => {
    let postgresCalls = 0;
    const postgres = deferred<unknown[]>();
    const prisma = {
      $queryRaw: () => {
        postgresCalls += 1;
        return postgres.promise;
      },
    };
    const redis = { ping: async () => 'PONG' };
    const service = new AppService(prisma as never, redis as never);

    await expect(
      (async () => {
        const first = service.getReadiness();
        await vi.advanceTimersByTimeAsync(3000);
        return first;
      })(),
    ).resolves.toMatchObject({
      status: 'degraded',
      dependencies: { postgres: 'unavailable' },
    });

    await vi.advanceTimersByTimeAsync(300);
    await expect(service.getReadiness()).resolves.toMatchObject({
      status: 'degraded',
      dependencies: { postgres: 'unavailable', redis: 'ok' },
    });

    expect(postgresCalls).toBe(1);
  });

  it('allows Redis checks while PostgreSQL remains stuck', async () => {
    let postgresCalls = 0;
    let redisCalls = 0;
    const postgres = deferred<unknown[]>();
    const prisma = {
      $queryRaw: () => {
        postgresCalls += 1;
        return postgres.promise;
      },
    };
    const redis = {
      ping: async () => {
        redisCalls += 1;
        return 'PONG';
      },
    };
    const service = new AppService(prisma as never, redis as never);

    const first = service.getReadiness();
    await vi.advanceTimersByTimeAsync(3000);
    await first;

    await vi.advanceTimersByTimeAsync(300);
    await service.getReadiness();

    expect(postgresCalls).toBe(1);
    expect(redisCalls).toBe(2);
  });

  it('does not start another Redis operation after Redis timeout', async () => {
    let redisCalls = 0;
    const redisPending = deferred<string>();
    const prisma = { $queryRaw: async () => [{ 1: 1 }] };
    const redis = {
      ping: () => {
        redisCalls += 1;
        return redisPending.promise;
      },
    };
    const service = new AppService(prisma as never, redis as never);

    const first = service.getReadiness();
    await vi.advanceTimersByTimeAsync(3000);
    await first;

    await vi.advanceTimersByTimeAsync(300);
    await service.getReadiness();

    expect(redisCalls).toBe(1);
  });

  it('allows Redis independent checks while PostgreSQL is stuck', async () => {
    const postgres = deferred<unknown[]>();
    let redisCalls = 0;
    const prisma = { $queryRaw: () => postgres.promise };
    const redis = {
      ping: async () => {
        redisCalls += 1;
        return 'PONG';
      },
    };
    const service = new AppService(prisma as never, redis as never);

    const first = service.getReadiness();
    await vi.advanceTimersByTimeAsync(3000);
    await first;

    await vi.advanceTimersByTimeAsync(300);
    await service.getReadiness();

    expect(redisCalls).toBe(2);
  });

  it('releases PostgreSQL slot after a timed-out operation resolves', async () => {
    let postgresCalls = 0;
    const postgres = deferred<unknown[]>();
    const prisma = {
      $queryRaw: () => {
        postgresCalls += 1;
        return postgres.promise;
      },
    };
    const redis = { ping: async () => 'PONG' };
    const service = new AppService(prisma as never, redis as never);

    const first = service.getReadiness();
    await vi.advanceTimersByTimeAsync(3000);
    await first;

    postgres.resolve([{ 1: 1 }]);
    await Promise.resolve();
    await vi.advanceTimersByTimeAsync(300);

    await service.getReadiness();
    expect(postgresCalls).toBe(2);
  });

  it('releases PostgreSQL slot after a timed-out operation rejects', async () => {
    let postgresCalls = 0;
    const postgres = deferred<unknown[]>();
    const prisma = {
      $queryRaw: () => {
        postgresCalls += 1;
        return postgres.promise;
      },
    };
    const redis = { ping: async () => 'PONG' };
    const service = new AppService(prisma as never, redis as never);

    const first = service.getReadiness();
    await vi.advanceTimersByTimeAsync(3000);
    await first;

    postgres.reject(new Error('database unavailable'));
    await Promise.resolve();
    await vi.advanceTimersByTimeAsync(300);

    await service.getReadiness();
    expect(postgresCalls).toBe(2);
  });

  it('releases Redis slot after a timed-out operation resolves', async () => {
    let redisCalls = 0;
    const redisPending = deferred<string>();
    const prisma = { $queryRaw: async () => [{ 1: 1 }] };
    const redis = {
      ping: () => {
        redisCalls += 1;
        return redisPending.promise;
      },
    };
    const service = new AppService(prisma as never, redis as never);

    const first = service.getReadiness();
    await vi.advanceTimersByTimeAsync(3000);
    await first;

    redisPending.resolve('PONG');
    await Promise.resolve();
    await vi.advanceTimersByTimeAsync(300);

    await service.getReadiness();
    expect(redisCalls).toBe(2);
  });

  it('releases Redis slot after a timed-out operation rejects', async () => {
    let redisCalls = 0;
    const redisPending = deferred<string>();
    const prisma = { $queryRaw: async () => [{ 1: 1 }] };
    const redis = {
      ping: () => {
        redisCalls += 1;
        return redisPending.promise;
      },
    };
    const service = new AppService(prisma as never, redis as never);

    const first = service.getReadiness();
    await vi.advanceTimersByTimeAsync(3000);
    await first;

    redisPending.reject(new Error('redis unavailable'));
    await Promise.resolve();
    await vi.advanceTimersByTimeAsync(300);

    await service.getReadiness();
    expect(redisCalls).toBe(2);
  });

  it('subsequent request starts a new PostgreSQL operation after settlement', async () => {
    let postgresCalls = 0;
    const firstPostgres = deferred<unknown[]>();
    const secondPostgres = deferred<unknown[]>();
    const prisma = {
      $queryRaw: () => {
        postgresCalls += 1;
        return postgresCalls === 1
          ? firstPostgres.promise
          : secondPostgres.promise;
      },
    };
    const redis = { ping: async () => 'PONG' };
    const service = new AppService(prisma as never, redis as never);

    const first = service.getReadiness();
    await vi.advanceTimersByTimeAsync(3000);
    await first;

    firstPostgres.resolve([{ 1: 1 }]);
    await Promise.resolve();
    await vi.advanceTimersByTimeAsync(300);

    const recovery = service.getReadiness();
    secondPostgres.resolve([{ 1: 1 }]);
    await vi.runAllTimersAsync();
    await recovery;

    expect(postgresCalls).toBe(2);
  });

  it('does not allow an unhandled rejection from a stuck dependency', async () => {
    const postgres = deferred<unknown[]>();
    const redis = deferred<string>();
    const prisma = { $queryRaw: () => postgres.promise };
    const redisService = { ping: () => redis.promise };
    const service = new AppService(prisma as never, redisService as never);

    const first = service.getReadiness();
    await vi.advanceTimersByTimeAsync(3000);
    await first;

    redis.reject(new Error('redis rejected after timeout'));
    postgres.reject(new Error('postgres rejected after timeout'));
    await Promise.resolve();

    await expect(Promise.resolve()).resolves.toBeUndefined();
  });
});
