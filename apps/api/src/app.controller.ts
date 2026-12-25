import { Controller, Get, Res } from '@nestjs/common';
import {
  ApiInternalServerErrorResponse,
  ApiOkResponse,
  ApiServiceUnavailableResponse,
  ApiTags,
} from '@nestjs/swagger';
import type { Response } from 'express';
import { AppService } from './app.service.js';

@ApiTags('health')
@Controller()
export class AppController {
  constructor(private readonly appService: AppService) {}

  @Get()
  @ApiOkResponse({ description: 'API name' })
  @ApiInternalServerErrorResponse({ description: 'Unexpected server error' })
  getHello(): string {
    return this.appService.getHello();
  }

  @Get('health')
  @ApiOkResponse({ description: 'Service health status' })
  @ApiInternalServerErrorResponse({ description: 'Unexpected server error' })
  async getHealth() {
    return this.appService.getHealth();
  }

  @Get('liveness')
  @ApiOkResponse({ description: 'API process is alive' })
  @ApiInternalServerErrorResponse({ description: 'Unexpected server error' })
  getLiveness() {
    return this.appService.getLiveness();
  }

  @Get('readiness')
  @ApiOkResponse({ description: 'API dependencies are ready' })
  @ApiServiceUnavailableResponse({
    description: 'One or more API dependencies are unavailable',
  })
  @ApiInternalServerErrorResponse({ description: 'Unexpected server error' })
  async getReadiness(@Res({ passthrough: true }) response: Response) {
    const result = await this.appService.getReadiness();
    if (result.status !== 'ok') {
      response.status(503);
    }
    return result;
  }
}
