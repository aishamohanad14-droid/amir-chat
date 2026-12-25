import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Post,
  Req,
  UseGuards,
} from '@nestjs/common';
import { IsNotEmpty, IsString, MaxLength } from 'class-validator';
import { AuthGuard } from '../common/auth.guard.js';
import { FriendsService } from './friends.service.js';

class FriendRequestDto {
  @IsString()
  @IsNotEmpty()
  @MaxLength(128)
  userId!: string;
}

@Controller('friends')
@UseGuards(AuthGuard)
export class FriendsController {
  constructor(private readonly friends: FriendsService) {}

  @Get()
  list(@Req() request: { userId: string }) {
    return this.friends.list(request.userId);
  }

  @Get('requests')
  requests(@Req() request: { userId: string }) {
    return this.friends.requests(request.userId);
  }

  @Post('requests')
  sendRequest(
    @Req() request: { userId: string },
    @Body() body: FriendRequestDto,
  ) {
    return this.friends.sendRequest(request.userId, body.userId);
  }

  @Post('requests/:requestId/accept')
  acceptRequest(
    @Req() request: { userId: string },
    @Param('requestId') requestId: string,
  ) {
    return this.friends.acceptRequest(request.userId, requestId);
  }

  @Post('requests/:requestId/decline')
  declineRequest(
    @Req() request: { userId: string },
    @Param('requestId') requestId: string,
  ) {
    return this.friends.declineRequest(request.userId, requestId);
  }

  @Delete(':userId')
  remove(@Req() request: { userId: string }, @Param('userId') userId: string) {
    return this.friends.remove(request.userId, userId);
  }
}
