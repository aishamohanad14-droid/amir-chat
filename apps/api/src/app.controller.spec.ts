import { Test, TestingModule } from '@nestjs/testing';
import { AppController } from './app.controller.js';
import { AppService } from './app.service.js';
import { PrismaService } from './database/prisma.service.js';
import { RedisService } from './database/redis.service.js';

describe('AppController', () => {
  let appController: AppController;

  beforeEach(async () => {
    const app: TestingModule = await Test.createTestingModule({
      controllers: [AppController],
      providers: [
        AppService,
        {
          provide: PrismaService,
          useValue: {
            $queryRaw: async () => [{ 1: 1 }],
          },
        },
        {
          provide: RedisService,
          useValue: {
            ping: async () => true,
          },
        },
      ],
    }).compile();

    appController = app.get<AppController>(AppController);
  });

  describe('root', () => {
    it('should return the API name', () => {
      expect(appController.getHello()).toBe('AMIR CHAT API');
    });
  });

  describe('health', () => {
    it('should return a health response', async () => {
      const health = await appController.getHealth();
      expect(health).toHaveProperty('status');
      expect(health).toHaveProperty('dependencies');
    });
  });

  describe('liveness and readiness', () => {
    it('should return an independent liveness response', () => {
      const liveness = appController.getLiveness();
      expect(liveness.status).toBe('ok');
      expect(liveness).toHaveProperty('timestamp');
    });

    it('should return readiness with mocked healthy dependencies', async () => {
      const readiness = await appController.getReadiness({
        status: () => ({}),
      } as never);
      expect(readiness.status).toBe('ok');
      expect(readiness.dependencies.postgres).toBe('ok');
      expect(readiness.dependencies.redis).toBe('ok');
    });
  });
});
