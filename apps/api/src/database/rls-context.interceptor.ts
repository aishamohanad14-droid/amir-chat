import {
  CallHandler,
  ExecutionContext,
  Injectable,
  NestInterceptor,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import type { Request } from 'express';
import type { Socket } from 'socket.io';
import { from, lastValueFrom, type Observable } from 'rxjs';
import { PrismaService } from './prisma.service.js';
import { SKIP_RLS_CONTEXT_KEY } from '../common/skip-rls-context.decorator.js';
import { ROLES_KEY, type AppRole } from '../common/roles.decorator.js';

interface AuthenticatedRequest extends Request {
  userId?: string;
}

@Injectable()
export class RlsContextInterceptor implements NestInterceptor {
  constructor(
    private readonly prisma: PrismaService,
    private readonly reflector: Reflector,
  ) {}

  intercept(context: ExecutionContext, next: CallHandler): Observable<unknown> {
    if (
      this.reflector.getAllAndOverride<boolean>(SKIP_RLS_CONTEXT_KEY, [
        context.getHandler(),
        context.getClass(),
      ])
    ) {
      return next.handle();
    }

    const operation = () => lastValueFrom(next.handle());

    if (context.getType() === 'ws') {
      const client = context.switchToWs().getClient<Socket>();
      const userId = client.data.userId;
      return typeof userId === 'string'
        ? from(this.prisma.withUserContext(userId, operation))
        : next.handle();
    }

    const request = context.switchToHttp().getRequest<AuthenticatedRequest>();
    if (request.userId) {
      const requiredRoles =
        this.reflector.getAllAndOverride<AppRole[]>(ROLES_KEY, [
          context.getHandler(),
          context.getClass(),
        ]) ?? [];
      const withContext = requiredRoles.includes('ADMIN')
        ? this.prisma.withAdminContext.bind(this.prisma)
        : this.prisma.withUserContext.bind(this.prisma);
      return from(withContext(request.userId, operation));
    }

    const url = request.originalUrl?.split('?')[0] ?? '';
    const authAction = /\/auth\/(login|register|refresh|google)$/.exec(url)?.[1];
    if (
      authAction === 'login' ||
      authAction === 'register' ||
      authAction === 'refresh' ||
      authAction === 'google'
    ) {
      return from(this.prisma.withAuthContext(authAction, operation));
    }
    return next.handle();
  }
}
