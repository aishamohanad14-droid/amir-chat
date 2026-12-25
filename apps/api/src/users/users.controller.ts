import {
  Controller,
  Delete,
  Get,
  Param,
  Post,
  Query,
  Req,
  UseGuards,
} from '@nestjs/common';
import { AuthGuard } from '../common/auth.guard.js';
import { UsersService } from './users.service.js';

@Controller('users')
@UseGuards(AuthGuard)
export class UsersController {
  constructor(private readonly users: UsersService) {}

  @Get('search')
  search(@Req() request: { userId: string }, @Query('q') query = '') {
    return this.users.search(request.userId, query);
  }

  @Get('blocks')
  listBlocks(@Req() request: { userId: string }) {
    return this.users.listBlocks(request.userId);
  }

  @Post('blocks/users/:userId')
  blockUser(
    @Req() request: { userId: string },
    @Param('userId') userId: string,
  ) {
    return this.users.blockUser(request.userId, userId);
  }

  @Delete('blocks/users/:userId')
  unblockUser(
    @Req() request: { userId: string },
    @Param('userId') userId: string,
  ) {
    return this.users.unblockUser(request.userId, userId);
  }

  @Post('blocks/rooms/:roomId')
  blockRoom(
    @Req() request: { userId: string },
    @Param('roomId') roomId: string,
  ) {
    return this.users.blockRoom(request.userId, roomId);
  }

  @Delete('blocks/rooms/:roomId')
  unblockRoom(
    @Req() request: { userId: string },
    @Param('roomId') roomId: string,
  ) {
    return this.users.unblockRoom(request.userId, roomId);
  }
}
