import { Module } from '@nestjs/common';
import { MessagingController } from './messaging.controller.js';
import { MessagingGateway } from './messaging.gateway.js';
import { MessagingService } from './messaging.service.js';
import { AuthGuard } from '../common/auth.guard.js';

@Module({
  controllers: [MessagingController],
  providers: [MessagingService, MessagingGateway, AuthGuard],
  exports: [MessagingGateway],
})
export class MessagingModule {}
