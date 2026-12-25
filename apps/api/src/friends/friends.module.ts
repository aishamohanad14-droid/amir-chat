import { Module } from '@nestjs/common';
import { FriendsController } from './friends.controller.js';
import { FriendsService } from './friends.service.js';
import { AuthGuard } from '../common/auth.guard.js';

@Module({
  controllers: [FriendsController],
  providers: [FriendsService, AuthGuard],
})
export class FriendsModule {}
