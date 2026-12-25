import {
  Body,
  Controller,
  Delete,
  Get,
  Post,
  Req,
  UseGuards,
} from '@nestjs/common';
import { AuthGuard } from '../common/auth.guard.js';
import { AuthRateLimitGuard } from '../common/auth-rate-limit.guard.js';
import { SkipRlsContext } from '../common/skip-rls-context.decorator.js';
import { AuthService } from './auth.service.js';
import { Transform } from 'class-transformer';
import {
  IsString,
  Matches,
  MaxLength,
  MinLength,
} from 'class-validator';
import { AUTH_HANDLE_PATTERN, normalizeAuthHandle } from './auth.validation.js';

class RegisterDto {
  @Transform(({ value }) => normalizeAuthHandle(value))
  @IsString()
  @Matches(AUTH_HANDLE_PATTERN)
  handle!: string;

  @IsString()
  @MinLength(2)
  @MaxLength(60)
  displayName!: string;

  @IsString()
  @MinLength(8)
  @MaxLength(256)
  password!: string;
}

class LoginDto {
  @Transform(({ value }) => normalizeAuthHandle(value))
  @IsString()
  @Matches(AUTH_HANDLE_PATTERN)
  handle!: string;

  @IsString()
  @MinLength(8)
  @MaxLength(256)
  password!: string;
}

class GoogleLoginDto {
  @IsString()
  @MinLength(20)
  @MaxLength(8192)
  idToken!: string;
}

class RefreshDto {
  @IsString()
  @Matches(/^[a-fA-F0-9]{64}$/)
  refreshToken!: string;
}

@Controller('auth')
export class AuthController {
  constructor(private readonly auth: AuthService) {}

  @Post('register')
  @UseGuards(AuthRateLimitGuard)
  register(@Body() body: RegisterDto) {
    return this.auth.register(body);
  }

  @Post('login')
  @UseGuards(AuthRateLimitGuard)
  login(@Body() body: LoginDto) {
    return this.auth.login(body);
  }

  @Post('google')
  @UseGuards(AuthRateLimitGuard)
  googleLogin(@Body() body: GoogleLoginDto) {
    return this.auth.googleLogin(body);
  }

  @Post('refresh')
  @UseGuards(AuthRateLimitGuard)
  @SkipRlsContext()
  refresh(@Body() body: RefreshDto) {
    return this.auth.refresh(body);
  }

  @Get('me')
  @UseGuards(AuthGuard)
  me(@Req() request: { userId: string }) {
    return this.auth.me(request.userId);
  }

  @Delete('session')
  @UseGuards(AuthGuard)
  logout(@Req() request: { userId: string; headers: Record<string, string> }) {
    return this.auth.logout(request.userId, request.headers.authorization);
  }
}
