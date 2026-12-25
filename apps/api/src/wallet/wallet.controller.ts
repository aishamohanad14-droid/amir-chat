import {
  BadRequestException,
  Body,
  Controller,
  Get,
  Post,
  Req,
  UseGuards,
} from '@nestjs/common';
import { AuthGuard } from '../common/auth.guard.js';
import { SkipRlsContext } from '../common/skip-rls-context.decorator.js';
import { WalletService } from './wallet.service.js';

@Controller('wallet')
@UseGuards(AuthGuard)
export class WalletController {
  constructor(private readonly wallet: WalletService) {}

  @Get()
  get(@Req() request: { userId: string }) {
    return this.wallet.get(request.userId);
  }

  @Get('transactions')
  transactions(@Req() request: { userId: string }) {
    return this.wallet.transactions(request.userId);
  }

  @Post(['verify-purchase', 'coin-purchase'])
  @SkipRlsContext()
  verifyPurchase(@Req() request: { userId: string }, @Body() body: unknown) {
    if (
      typeof body !== 'object' ||
      body === null ||
      !('purchaseToken' in body) ||
      typeof body.purchaseToken !== 'string' ||
      !('productId' in body) ||
      typeof body.productId !== 'string'
    ) {
      throw new BadRequestException(
        'Purchase token and product id are required',
      );
    }
    return this.wallet.verifyPurchase(request.userId, {
      purchaseToken: body.purchaseToken,
      productId: body.productId,
    });
  }
}
