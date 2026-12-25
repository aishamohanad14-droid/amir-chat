import { readFile } from 'node:fs/promises';
import { resolve } from 'node:path';
import { Test, TestingModule } from '@nestjs/testing';
import { INestApplication } from '@nestjs/common';
import { App } from 'supertest/types.js';
import { SwaggerModule, DocumentBuilder } from '@nestjs/swagger';
import { AppModule } from './../src/app.module.js';
import { PrismaService } from './../src/database/prisma.service.js';
import { RedisService } from './../src/database/redis.service.js';

describe('Foundation OpenAPI contract (e2e)', () => {
  let app: INestApplication<App>;

  beforeAll(async () => {
    const moduleFixture: TestingModule = await Test.createTestingModule({
      imports: [AppModule],
    })
      .overrideProvider(PrismaService)
      .useValue({ $queryRaw: async () => [{ 1: 1 }] })
      .overrideProvider(RedisService)
      .useValue({ ping: async () => true })
      .compile();

    app = moduleFixture.createNestApplication();
    app.setGlobalPrefix('api');
    await app.init();
  });

  it('runtime Swagger includes all foundation paths', () => {
    const config = new DocumentBuilder()
      .setTitle('AMIR CHAT API')
      .setDescription('Social voice platform API')
      .setVersion('1.0')
      .build();
    const document = SwaggerModule.createDocument(app, config);
    expect(document.paths?.['/api']).toBeDefined();
    expect(document.paths?.['/api/health']).toBeDefined();
    expect(document.paths?.['/api/liveness']).toBeDefined();
    expect(document.paths?.['/api/readiness']).toBeDefined();
    expect(
      document.paths?.['/api/readiness']?.get?.responses?.['503'],
    ).toBeDefined();
    expect(
      document.paths?.['/api/liveness']?.get?.responses?.['500'],
    ).toBeDefined();
  });

  it('checked-in OpenAPI includes the same foundation paths', async () => {
    const openApi = await readFile(
      resolve(process.cwd(), '../../docs/openapi.yaml'),
      'utf8',
    );
    expect(openApi).toContain('/api/health');
    expect(openApi).toContain('/api/liveness');
    expect(openApi).toContain('/api/readiness');
    expect(openApi).toContain('ApiErrorEnvelope');
    expect(openApi).toContain('ValidationErrorDetail');
  });

  afterAll(async () => {
    await app.close();
  });
});
