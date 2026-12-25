import { Module } from '@nestjs/common';
import { AuthService } from './auth.service.js';
import { AuthController } from './auth.controller.js';
import { AuthRateLimitGuard } from '../common/auth-rate-limit.guard.js';
import { AuthGuard } from '../common/auth.guard.js';
import { GoogleIdTokenVerifier } from './google-id-token-verifier.js';

@Module({
  providers: [
    AuthService,
    AuthRateLimitGuard,
    AuthGuard,
    GoogleIdTokenVerifier,
  ],
  controllers: [AuthController],
})
export class AuthModule {}
