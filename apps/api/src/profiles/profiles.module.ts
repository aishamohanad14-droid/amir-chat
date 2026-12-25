import { Module } from '@nestjs/common';
import { ProfilesController } from './profiles.controller.js';
import { ProfilesService } from './profiles.service.js';
import { AuthGuard } from '../common/auth.guard.js';

@Module({
  controllers: [ProfilesController],
  providers: [ProfilesService, AuthGuard],
})
export class ProfilesModule {}
