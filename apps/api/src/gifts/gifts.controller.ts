import { Body, Controller, Get, Post, Req, UseGuards } from '@nestjs/common';
import { IsNotEmpty, IsString, MaxLength } from 'class-validator';
import { AuthGuard } from '../common/auth.guard.js';
import { GiftsService } from './gifts.service.js';

class SendGiftDto {
  @IsString()
  @IsNotEmpty()
  @MaxLength(64)
  giftId!: string;

  @IsString()
  @IsNotEmpty()
  @MaxLength(128)
  receiverId!: string;

  @IsString()
  @IsNotEmpty()
  @MaxLength(128)
  roomId!: string;
}

@Controller('gifts')
@UseGuards(AuthGuard)
export class GiftsController {
  constructor(private readonly gifts: GiftsService) {}

  @Get()
  list() {
    return this.gifts.list();
  }

  @Post('send')
  send(@Req() request: { userId: string }, @Body() body: SendGiftDto) {
    return this.gifts.send(
      request.userId,
      body.giftId,
      body.receiverId,
      body.roomId,
    );
  }
}
