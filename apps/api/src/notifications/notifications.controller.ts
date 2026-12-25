import {
  Controller,
  Get,
  Param,
  Patch,
  Post,
  Req,
  UseGuards,
} from '@nestjs/common';
import { AuthGuard } from '../common/auth.guard.js';
import { NotificationsService } from './notifications.service.js';

@Controller('notifications')
@UseGuards(AuthGuard)
export class NotificationsController {
  constructor(private readonly notifications: NotificationsService) {}

  @Get()
  list(@Req() request: { userId: string }) {
    return this.notifications.list(request.userId);
  }

  @Patch('read-all')
  markAllRead(@Req() request: { userId: string }) {
    return this.notifications.markAllRead(request.userId);
  }

  @Post(':id/read')
  markRead(@Req() request: { userId: string }, @Param('id') id: string) {
    return this.notifications.markRead(request.userId, id);
  }
}
