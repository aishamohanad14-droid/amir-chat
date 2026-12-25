import {
  Body,
  Controller,
  Get,
  Param,
  Patch,
  Post,
  Req,
  UseGuards,
} from '@nestjs/common';
import { IsBoolean } from 'class-validator';
import { AuthGuard } from '../common/auth.guard.js';
import { Roles } from '../common/roles.decorator.js';
import { RolesGuard } from '../common/roles.guard.js';
import { SkipRlsContext } from '../common/skip-rls-context.decorator.js';
import { AdminService } from './admin.service.js';

class SetUserStatusDto {
  @IsBoolean()
  banned!: boolean;
}

@Controller('admin')
@UseGuards(AuthGuard, RolesGuard)
@Roles('ADMIN')
export class AdminController {
  constructor(private readonly admin: AdminService) {}

  @Get()
  overview() {
    return this.admin.overview();
  }

  @Get('users')
  users() {
    return this.admin.users();
  }

  @Get('rooms')
  rooms() {
    return this.admin.rooms();
  }

  @Patch('users/:id/status')
  @SkipRlsContext()
  setUserStatus(
    @Req() request: { userId: string },
    @Param('id') userId: string,
    @Body() body: SetUserStatusDto,
  ) {
    return this.admin.setUserBanned(request.userId, userId, body.banned);
  }

  @Post('rooms/:id/close')
  @SkipRlsContext()
  closeRoom(@Req() request: { userId: string }, @Param('id') roomId: string) {
    return this.admin.closeRoom(request.userId, roomId);
  }
}
