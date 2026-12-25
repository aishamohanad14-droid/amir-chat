import { Module } from '@nestjs/common';
import { VipController } from './vip.controller.js';
import { VipService } from './vip.service.js';
import { AuthGuard } from '../common/auth.guard.js';

@Module({
  controllers: [VipController],
  providers: [VipService, AuthGuard],
})
export class VipModule {}
