import {
  Body,
  Controller,
  Get,
  Param,
  Post,
  Req,
  UseGuards,
} from '@nestjs/common';
import { AuthGuard } from '../common/auth.guard.js';
import { MessagingGateway } from './messaging.gateway.js';
import { MessagingService } from './messaging.service.js';

@Controller('messaging')
@UseGuards(AuthGuard)
export class MessagingController {
  constructor(
    private readonly messaging: MessagingService,
    private readonly gateway: MessagingGateway,
  ) {}

  @Get('support/messages')
  listSupportMessages(@Req() request: { userId: string }) {
    return this.messaging.listSupportMessages(request.userId);
  }

  @Post('support/messages')
  async sendSupportMessage(
    @Req() request: { userId: string },
    @Body() body: { body?: unknown },
  ) {
    const message = await this.messaging.sendSupportMessage(
      request.userId,
      body?.body,
    );
    this.gateway.publishSupportMessage(message);
    return message;
  }

  @Get('rooms/:roomId/messages')
  listRoomMessages(
    @Req() request: { userId: string },
    @Param('roomId') roomId: string,
  ) {
    return this.messaging.listRoomMessages(request.userId, roomId);
  }

  @Post('rooms/:roomId/messages')
  async sendRoomMessage(
    @Req() request: { userId: string },
    @Param('roomId') roomId: string,
    @Body() body: { body?: unknown },
  ) {
    const message = await this.messaging.sendRoomMessage(
      request.userId,
      roomId,
      body?.body,
    );
    this.gateway.publishRoomMessage(roomId, message);
    return message;
  }

  @Get('direct')
  listDirectConversations(@Req() request: { userId: string }) {
    return this.messaging.listDirectConversations(request.userId);
  }

  @Post('direct/:peerId')
  getDirectConversation(
    @Req() request: { userId: string },
    @Param('peerId') peerId: string,
  ) {
    return this.messaging.getDirectConversation(request.userId, peerId);
  }

  @Get('direct/:peerId/messages')
  listDirectMessages(
    @Req() request: { userId: string },
    @Param('peerId') peerId: string,
  ) {
    return this.messaging.listDirectMessages(request.userId, peerId);
  }

  @Post('direct/:peerId/messages')
  async sendDirectMessage(
    @Req() request: { userId: string },
    @Param('peerId') peerId: string,
    @Body() body: { body?: unknown },
  ) {
    const conversation = await this.messaging.getDirectConversation(
      request.userId,
      peerId,
    );
    const message = await this.messaging.sendDirectMessage(
      request.userId,
      peerId,
      body?.body,
    );
    this.gateway.publishDirectMessage(conversation.id, message);
    return message;
  }
}
