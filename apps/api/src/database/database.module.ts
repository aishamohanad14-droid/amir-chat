import { Global, Module } from '@nestjs/common';
import { PrismaModule } from './prisma.module.js';
import { RedisService } from './redis.service.js';

@Global()
@Module({
  imports: [PrismaModule],
  providers: [RedisService],
  exports: [PrismaModule, RedisService],
})
export class DatabaseModule {}
