import { Body, Controller, Get, Post, Req, UseGuards } from '@nestjs/common';
import { IsIn, IsInt, Min } from 'class-validator';
import { AuthGuard } from '../common/auth.guard.js';
import { VipService } from './vip.service.js';

class VipPurchaseDto {
  @IsInt()
  @Min(1)
  tier!: number;
}

class NobilityPurchaseDto {
  @IsIn(['BRONZE', 'SILVER', 'GOLD', 'DIAMOND', 'LEGENDARY', 'ROYAL'])
  tier!: string;
}

@Controller('subscriptions')
@UseGuards(AuthGuard)
export class VipController {
  constructor(private readonly vip: VipService) {}

  @Get('vip')
  getVip(@Req() request: { userId: string }) {
    return this.vip.getVip(request.userId);
  }

  @Get('vip/catalog')
  vipCatalog() {
    return this.vip.vipCatalog();
  }

  @Post('vip')
  subscribeVip(
    @Req() request: { userId: string },
    @Body() body: VipPurchaseDto,
  ) {
    return this.vip.subscribeVip(request.userId, body.tier);
  }

  @Get('nobility')
  getNobility(@Req() request: { userId: string }) {
    return this.vip.getNobility(request.userId);
  }

  @Get('nobility/catalog')
  nobilityCatalog() {
    return this.vip.nobilityCatalog();
  }

  @Post('nobility')
  subscribeNobility(
    @Req() request: { userId: string },
    @Body() body: NobilityPurchaseDto,
  ) {
    return this.vip.subscribeNobility(request.userId, body.tier);
  }
}
