import { Logger, ValidationPipe } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { NestFactory } from '@nestjs/core';
import { loadEnvFile } from 'node:process';
import { existsSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import express, {
  type NextFunction,
  type Request,
  type Response,
} from 'express';
import { DocumentBuilder, SwaggerModule } from '@nestjs/swagger';
import { HttpExceptionFilter } from './common/filters/http-exception.filter.js';
import { isOriginAllowed, isTrustedLocalProxy } from './config/cors.policy.js';

const apiEnvironmentFile = fileURLToPath(new URL('../.env', import.meta.url));
if (
  process.env.NODE_ENV?.trim().toLowerCase() !== 'test' &&
  existsSync(apiEnvironmentFile)
) {
  loadEnvFile(apiEnvironmentFile);
}

async function bootstrap() {
  const { AppModule } = await import('./app.module.js');
  const app = await NestFactory.create(AppModule, { bodyParser: false });
  app.getHttpAdapter().getInstance().disable('x-powered-by');
  const standardJsonParser = express.json({ limit: '100kb' });
  const avatarJsonParser = express.json({ limit: '7mb' });
  app.use((request: Request, response: Response, next: NextFunction) => {
    const parser =
      request.path === '/api/profiles/me/avatar'
        ? avatarJsonParser
        : standardJsonParser;
    parser(request, response, next);
  });
  app.useGlobalPipes(
    new ValidationPipe({
      whitelist: true,
      forbidNonWhitelisted: true,
      transform: true,
    }),
  );
  app.use(
    (
      request: { path?: string },
      response: {
        setHeader(name: string, value: string): void;
      },
      next: () => void,
    ) => {
      response.setHeader('X-Content-Type-Options', 'nosniff');
      response.setHeader('X-Frame-Options', 'DENY');
      response.setHeader('Referrer-Policy', 'no-referrer');
      if (process.env.NODE_ENV === 'production') {
        response.setHeader('Strict-Transport-Security', 'max-age=31536000');
      }
      if (!request.path?.startsWith('/docs')) {
        response.setHeader(
          'Content-Security-Policy',
          "default-src 'none'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'",
        );
      }
      next();
    },
  );
  const configService = app.get(ConfigService);
  const corsOrigins = configService.get<string[]>('corsOrigins') ?? [];
  const trustLocalProxy =
    configService.get<boolean>('trustLocalProxy') ?? false;
  app
    .getHttpAdapter()
    .getInstance()
    .set('trust proxy', trustLocalProxy ? isTrustedLocalProxy : false);
  app.enableCors({
    origin: (
      origin: string | undefined,
      callback: (error: Error | null, allow?: boolean) => void,
    ) => {
      callback(null, isOriginAllowed(origin, corsOrigins));
    },
    credentials: true,
  });
  app.setGlobalPrefix('api');
  app.useGlobalFilters(new HttpExceptionFilter(app.getHttpAdapter()));

  if (configService.get<boolean>('swaggerEnabled') === true) {
    const config = new DocumentBuilder()
      .setTitle('AMIR CHAT API')
      .setDescription('Social voice platform API')
      .setVersion('1.0')
      .addBearerAuth()
      .build();
    const document = SwaggerModule.createDocument(app, config);
    SwaggerModule.setup('docs', app, document);
  }

  const port = configService.get<number>('apiPort') ?? 3001;
  const host = configService.get<string>('apiHost') ?? '127.0.0.1';
  await app.listen(port, host);
  Logger.log(`AMIR CHAT API listening on http://${host}:${port}`, 'Bootstrap');
}
await bootstrap();
