import {
  Body,
  Controller,
  Get,
  Patch,
  Post,
  Req,
  UseGuards,
} from '@nestjs/common';
import {
  IsBase64,
  IsOptional,
  IsString,
  MaxLength,
  MinLength,
} from 'class-validator';
import { AuthGuard } from '../common/auth.guard.js';
import { SkipRlsContext } from '../common/skip-rls-context.decorator.js';
import { ProfilesService } from './profiles.service.js';

class UpdateProfileDto {
  @IsOptional()
  @IsString()
  @MinLength(2)
  @MaxLength(60)
  displayName?: string;

  @IsOptional()
  @IsString()
  @MaxLength(240)
  bio?: string;
}

class ImageDto {
  @IsString()
  @IsBase64()
  @MaxLength(7000000)
  data!: string;

  @IsOptional()
  @IsString()
  mimeType?: string;
}

@Controller('profiles')
@UseGuards(AuthGuard)
export class ProfilesController {
  constructor(private readonly profiles: ProfilesService) {}

  @Get('me')
  me(@Req() request: { userId: string }) {
    return this.profiles.me(request.userId);
  }

  @Patch('me')
  update(@Req() request: { userId: string }, @Body() body: UpdateProfileDto) {
    return this.profiles.update(request.userId, body);
  }

  @Post('me/avatar')
  @SkipRlsContext()
  avatar(@Req() request: { userId: string }, @Body() body: ImageDto) {
    return this.profiles.avatar(request.userId, body);
  }
}
