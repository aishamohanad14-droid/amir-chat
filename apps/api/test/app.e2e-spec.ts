import { Test, TestingModule } from '@nestjs/testing';
import { INestApplication, ValidationPipe } from '@nestjs/common';
import request from 'supertest';
import { App } from 'supertest/types.js';
import { AppModule } from './../src/app.module.js';
import { PrismaService } from './../src/database/prisma.service.js';
import { RedisService } from './../src/database/redis.service.js';
import { HttpExceptionFilter } from './../src/common/filters/http-exception.filter.js';
import { isOriginAllowed } from './../src/config/cors.policy.js';

describe('Foundation API (e2e)', () => {
  let app: INestApplication<App>;

  beforeEach(async () => {
    const moduleFixture: TestingModule = await Test.createTestingModule({
      imports: [AppModule],
    })
      .overrideProvider(PrismaService)
      .useValue({
        $queryRaw: async () => [{ 1: 1 }],
      })
      .overrideProvider(RedisService)
      .useValue({
        ping: async () => true,
      })
      .compile();

    app = moduleFixture.createNestApplication();
    app.enableCors({
      origin: (
        origin: string | undefined,
        callback: (error: Error | null, allow?: boolean) => void,
      ) => {
        callback(
          null,
          isOriginAllowed(origin, [
            'http://localhost:3000',
            'http://localhost:3002',
          ]),
        );
      },
      credentials: true,
    });
    app.setGlobalPrefix('api');
    app.useGlobalFilters(new HttpExceptionFilter(app.getHttpAdapter()));
    app.useGlobalPipes(
      new ValidationPipe({
        whitelist: true,
        forbidNonWhitelisted: true,
        transform: true,
      }),
    );
    await app.init();
  });

  it('GET /api returns the API name', () =>
    request(app.getHttpServer())
      .get('/api')
      .expect(200)
      .expect('AMIR CHAT API'));

  it('GET /api/liveness is independent of dependencies', () =>
    request(app.getHttpServer())
      .get('/api/liveness')
      .expect(200)
      .expect(({ body }) => {
        expect(body.status).toBe('ok');
        expect(body.timestamp).toBeTruthy();
      }));

  it('GET /api/readiness reports mocked healthy dependencies', () =>
    request(app.getHttpServer())
      .get('/api/readiness')
      .expect(200)
      .expect(({ body }) => {
        expect(body.status).toBe('ok');
        expect(body.dependencies.postgres).toBe('ok');
        expect(body.dependencies.redis).toBe('ok');
      }));

  it('GET /api/health preserves the compatibility contract', () =>
    request(app.getHttpServer())
      .get('/api/health')
      .expect(200)
      .expect(({ body }) => {
        expect(['ok', 'degraded']).toContain(body.status);
        expect(body.timestamp).toBeTruthy();
      }));

  it('unknown route returns the safe envelope', () =>
    request(app.getHttpServer())
      .get(
        '/api/unknown-route?token=SECRET_TEST_VALUE&password=SECRET_TEST_VALUE&email=SECRET_TEST_VALUE',
      )
      .expect(404)
      .expect(({ body }) => {
        expect(body.statusCode).toBe(404);
        expect(body.code).toBe('NOT_FOUND');
        expect(body.correlationId).toBeTruthy();
        expect(body.timestamp).toBeTruthy();
        expect(body.path).toBe('/api/unknown-route');
        expect(JSON.stringify(body)).not.toContain('stack');
        expect(JSON.stringify(body)).not.toContain('SECRET_TEST_VALUE');
      }));

  it('generated correlation ID is returned in response header', async () => {
    const response = await request(app.getHttpServer())
      .get('/api/liveness')
      .expect(200);
    expect(response.headers['x-correlation-id']).toMatch(
      /^[A-Za-z0-9][A-Za-z0-9._:-]{0,63}$/,
    );
  });

  it('accepts a valid supplied correlation ID', async () => {
    const response = await request(app.getHttpServer())
      .get('/api/liveness')
      .set('x-correlation-id', 'qa-correlation-1')
      .expect(200);
    expect(response.headers['x-correlation-id']).toBe('qa-correlation-1');
  });

  it('allows an exact CORS origin', () =>
    request(app.getHttpServer())
      .get('/api/liveness')
      .set('Origin', 'http://localhost:3000')
      .expect('access-control-allow-origin', 'http://localhost:3000')
      .expect(200));

  it('rejects an unapproved CORS origin', () =>
    request(app.getHttpServer())
      .get('/api/liveness')
      .set('Origin', 'https://evil.example.com')
      .expect(200)
      .expect((response) => {
        expect(response.headers['access-control-allow-origin']).toBeUndefined();
      }));

  it('handles CORS preflight OPTIONS', () =>
    request(app.getHttpServer())
      .options('/api/liveness')
      .set('Origin', 'http://localhost:3002')
      .set('Access-Control-Request-Method', 'GET')
      .expect(204));

  afterEach(async () => {
    await app.close();
  });
});
