import { Injectable, Logger } from '@nestjs/common';
import { PrismaService } from './database/prisma.service.js';
import { RedisService } from './database/redis.service.js';

export interface ReadinessResult {
  status: 'ok' | 'degraded';
  timestamp: string;
  dependencies: {
    api: 'ok';
    postgres: 'ok' | 'unavailable';
    redis: 'ok' | 'unavailable';
  };
}

@Injectable()
export class AppService {
  private readonly logger = new Logger(AppService.name);
  private readinessCheckInFlight?: Promise<ReadinessResult>;
  private readinessCache?: { result: ReadinessResult; expiresAt: number };
  private readinessCacheMs = 250;
  private postgresOperation?: Promise<boolean>;
  private redisOperation?: Promise<boolean>;

  constructor(
    private readonly prisma: PrismaService,
    private readonly redis: RedisService,
  ) {}

  getHello(): string {
    return 'AMIR CHAT API';
  }

  getLiveness() {
    return {
      status: 'ok' as const,
      timestamp: new Date().toISOString(),
    };
  }

  async getReadiness() {
    const now = Date.now();
    if (this.readinessCheckInFlight) {
      return this.readinessCheckInFlight;
    }
    if (this.readinessCache && this.readinessCache.expiresAt > now) {
      return this.readinessCache.result;
    }

    this.readinessCheckInFlight = this.runReadinessCheck();
    try {
      const result = await this.readinessCheckInFlight;
      this.readinessCache = {
        result,
        expiresAt: Date.now() + this.readinessCacheMs,
      };
      return result;
    } finally {
      this.readinessCheckInFlight = undefined;
    }
  }

  private async runReadinessCheck(): Promise<ReadinessResult> {
    const postgres = this.getPostgresOperation();
    const redis = this.getRedisOperation();

    const [database, cache] = await Promise.all([
      postgres.started
        ? this.withTimeout(postgres.operation, 3000)
        : Promise.resolve(false),
      redis.started
        ? this.withTimeout(redis.operation, 3000)
        : Promise.resolve(false),
    ]);

    const status = database && cache ? 'ok' : 'degraded';
    if (!database) {
      this.logger.warn('PostgreSQL readiness check did not succeed.');
    }
    return {
      status,
      timestamp: new Date().toISOString(),
      dependencies: {
        api: 'ok',
        postgres: database ? 'ok' : 'unavailable',
        redis: cache ? 'ok' : 'unavailable',
      },
    };
  }

  private getPostgresOperation(): {
    operation: Promise<boolean>;
    started: boolean;
  } {
    if (this.postgresOperation) {
      return { operation: this.postgresOperation, started: false };
    }

    let operation!: Promise<boolean>;
    operation = (async () => {
      try {
        await this.prisma.$queryRaw`SELECT 1`;
        return true;
      } catch (error) {
        const code =
          typeof error === 'object' &&
          error !== null &&
          'code' in error &&
          typeof error.code === 'string'
            ? ` (${error.code})`
            : '';
        this.logger.warn(`PostgreSQL readiness query failed${code}.`);
        return false;
      } finally {
        if (this.postgresOperation === operation) {
          this.postgresOperation = undefined;
        }
      }
    })();

    this.postgresOperation = operation;
    return { operation, started: true };
  }

  private getRedisOperation(): {
    operation: Promise<boolean>;
    started: boolean;
  } {
    if (this.redisOperation) {
      return { operation: this.redisOperation, started: false };
    }

    let operation!: Promise<boolean>;
    operation = (async () => {
      try {
        const result: unknown = await this.redis.ping();
        return result === 'PONG' || result === true;
      } catch {
        return false;
      } finally {
        if (this.redisOperation === operation) {
          this.redisOperation = undefined;
        }
      }
    })();

    this.redisOperation = operation;
    return { operation, started: true };
  }

  async getHealth() {
    return this.getReadiness();
  }

  private async withTimeout<T>(promise: Promise<T>, milliseconds: number) {
    let timeout: NodeJS.Timeout | undefined;
    const timeoutPromise = new Promise<T | undefined>((resolve) => {
      timeout = setTimeout(() => resolve(undefined), milliseconds);
    });
    try {
      const result = await Promise.race([promise, timeoutPromise]);
      return result;
    } finally {
      if (timeout) {
        clearTimeout(timeout);
      }
    }
  }
}
