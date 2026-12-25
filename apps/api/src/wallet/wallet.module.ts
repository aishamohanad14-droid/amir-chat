import { Module } from '@nestjs/common';
import { WalletController } from './wallet.controller.js';
import { GooglePlayReceiptVerifier } from './google-play-receipt-verifier.js';
import { WalletService } from './wallet.service.js';
import { AuthGuard } from '../common/auth.guard.js';

@Module({
  controllers: [WalletController],
  providers: [WalletService, GooglePlayReceiptVerifier, AuthGuard],
})
export class WalletModule {}
