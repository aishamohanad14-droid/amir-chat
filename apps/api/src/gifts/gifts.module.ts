import { Module } from '@nestjs/common';
import { GiftsController } from './gifts.controller.js';
import { GiftsService } from './gifts.service.js';
import { AuthGuard } from '../common/auth.guard.js';
import { MessagingModule } from '../messaging/messaging.module.js';

@Module({
  imports: [MessagingModule],
  controllers: [GiftsController],
  providers: [GiftsService, AuthGuard],
})
export class GiftsModule {}
