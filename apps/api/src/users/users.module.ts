import { Module } from '@nestjs/common';
import { UsersService } from './users.service.js';
import { UsersController } from './users.controller.js';
import { AuthGuard } from '../common/auth.guard.js';

@Module({
  providers: [UsersService, AuthGuard],
  controllers: [UsersController],
})
export class UsersModule {}
