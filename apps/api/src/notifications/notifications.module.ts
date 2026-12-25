import { Module } from '@nestjs/common';
import { NotificationsController } from './notifications.controller.js';
import { NotificationsService } from './notifications.service.js';
import { AuthGuard } from '../common/auth.guard.js';

@Module({
  controllers: [NotificationsController],
  providers: [NotificationsService, AuthGuard],
})
export class NotificationsModule {}
