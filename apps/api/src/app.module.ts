import { MiddlewareConsumer, Module, NestModule } from '@nestjs/common';
import { APP_INTERCEPTOR } from '@nestjs/core';
import { ConfigModule } from '@nestjs/config';
import { fileURLToPath } from 'node:url';
import { AppController } from './app.controller.js';
import { AppService } from './app.service.js';
import { AuthModule } from './auth/auth.module.js';
import { UsersModule } from './users/users.module.js';
import { ProfilesModule } from './profiles/profiles.module.js';
import { RoomsModule } from './rooms/rooms.module.js';
import { MessagingModule } from './messaging/messaging.module.js';
import { FriendsModule } from './friends/friends.module.js';
import { NotificationsModule } from './notifications/notifications.module.js';
import { WalletModule } from './wallet/wallet.module.js';
import { GiftsModule } from './gifts/gifts.module.js';
import { VipModule } from './vip/vip.module.js';
import { GamesModule } from './games/games.module.js';
import { FamiliesModule } from './families/families.module.js';
import { ModerationModule } from './moderation/moderation.module.js';
import { AdminModule } from './admin/admin.module.js';
import { UploadsModule } from './uploads/uploads.module.js';
import { DatabaseModule } from './database/database.module.js';
import { correlationIdMiddleware } from './common/middleware/correlation-id.middleware.js';
import { validateEnvironment } from './config/environment.validation.js';
import { RlsContextInterceptor } from './database/rls-context.interceptor.js';

@Module({
  imports: [
    ConfigModule.forRoot({
      isGlobal: true,
      envFilePath: fileURLToPath(new URL('../.env', import.meta.url)),
      ignoreEnvFile: process.env.NODE_ENV?.trim().toLowerCase() === 'test',
      validate: validateEnvironment,
    }),
    DatabaseModule,
    AuthModule,
    UsersModule,
    ProfilesModule,
    RoomsModule,
    MessagingModule,
    FriendsModule,
    NotificationsModule,
    WalletModule,
    GiftsModule,
    VipModule,
    GamesModule,
    FamiliesModule,
    ModerationModule,
    AdminModule,
    UploadsModule,
  ],
  controllers: [AppController],
  providers: [
    AppService,
    {
      provide: APP_INTERCEPTOR,
      useClass: RlsContextInterceptor,
    },
  ],
})
export class AppModule implements NestModule {
  configure(consumer: MiddlewareConsumer): void {
    consumer.apply(correlationIdMiddleware).forRoutes('*');
  }
}
