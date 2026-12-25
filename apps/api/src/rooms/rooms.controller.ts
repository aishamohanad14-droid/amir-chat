import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  ParseIntPipe,
  Patch,
  Post,
  Query,
  Req,
  UseGuards,
} from '@nestjs/common';
import {
  IsBoolean,
  IsOptional,
  IsString,
  MaxLength,
  MinLength,
} from 'class-validator';
import { AuthGuard } from '../common/auth.guard.js';
import { RoomsGateway } from './rooms.gateway.js';
import { RoomsService } from './rooms.service.js';

class CreateRoomDto {
  @IsString()
  @MinLength(2)
  @MaxLength(80)
  title!: string;

  @IsOptional()
  @IsString()
  @MaxLength(600)
  description?: string;

  @IsOptional()
  @IsString()
  @MaxLength(30)
  category?: string;

  @IsOptional()
  @IsString()
  coverUrl?: string;

  @IsOptional()
  @IsString()
  imageUrl?: string;
}

class UpdateRoomDto extends CreateRoomDto {
  @IsOptional()
  @IsBoolean()
  isLive?: boolean;
}

class SetSeatMutedDto {
  @IsBoolean()
  muted!: boolean;
}

class BanParticipantDto {
  @IsOptional()
  @IsString()
  @MaxLength(240)
  reason?: string;
}

@Controller('rooms')
@UseGuards(AuthGuard)
export class RoomsController {
  constructor(
    private readonly rooms: RoomsService,
    private readonly gateway: RoomsGateway,
  ) {}

  @Get()
  list(
    @Req() request: { userId: string },
    @Query('category') category?: string,
  ) {
    return this.rooms.list(request.userId, category);
  }

  @Get(':id')
  get(@Param('id') id: string) {
    return this.rooms.get(id);
  }

  @Post()
  async create(
    @Req() request: { userId: string },
    @Body() body: CreateRoomDto,
  ) {
    const room = await this.rooms.create(request.userId, body);
    this.gateway.publishRoomsUpdated();
    return room;
  }

  @Patch(':id')
  async update(
    @Req() request: { userId: string },
    @Param('id') id: string,
    @Body() body: UpdateRoomDto,
  ) {
    const room = await this.rooms.update(request.userId, id, body);
    this.gateway.publishRoomsUpdated();
    return room;
  }

  @Post(':id/voice-token')
  voiceToken(@Req() request: { userId: string }, @Param('id') id: string) {
    return this.rooms.voiceToken(request.userId, id);
  }

  @Get(':id/seats')
  listSeats(@Param('id') id: string) {
    return this.rooms.listSeats(id);
  }

  @Post(':id/seats/:seatIndex/join')
  async joinSeat(
    @Req() request: { userId: string },
    @Param('id') id: string,
    @Param('seatIndex', ParseIntPipe) seatIndex: number,
  ) {
    const seat = await this.rooms.joinSeat(request.userId, id, seatIndex);
    await this.broadcastSeats(id);
    return seat;
  }

  @Delete(':id/seats/leave')
  async leaveSeat(@Req() request: { userId: string }, @Param('id') id: string) {
    const result = await this.rooms.leaveSeat(request.userId, id);
    await this.broadcastSeats(id);
    return result;
  }

  @Patch(':id/seats/mute')
  async setSeatMuted(
    @Req() request: { userId: string },
    @Param('id') id: string,
    @Body() body: SetSeatMutedDto,
  ) {
    const seat = await this.rooms.setSeatMuted(request.userId, id, body.muted);
    await this.broadcastSeats(id);
    return seat;
  }

  @Post(':id/bans/:userId')
  async banParticipant(
    @Req() request: { userId: string },
    @Param('id') id: string,
    @Param('userId') userId: string,
    @Body() body?: BanParticipantDto,
  ) {
    const result = await this.rooms.banUser(
      request.userId,
      id,
      userId,
      body?.reason,
    );
    await this.broadcastSeats(id);
    return result;
  }

  @Delete(':id/bans/:userId')
  unbanParticipant(
    @Req() request: { userId: string },
    @Param('id') id: string,
    @Param('userId') userId: string,
  ) {
    return this.rooms.unbanUser(request.userId, id, userId);
  }

  private async broadcastSeats(roomId: string): Promise<void> {
    this.gateway.publishSeats(roomId, await this.rooms.listSeats(roomId));
    this.gateway.publishRoomsUpdated();
  }
}
