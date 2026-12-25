import {
  CanActivate,
  ExecutionContext,
  ForbiddenException,
  Injectable,
  UnauthorizedException,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import type { Request } from 'express';
import { PrismaService } from '../database/prisma.service.js';
import { ROLES_KEY, type AppRole } from './roles.decorator.js';

interface AuthenticatedRequest extends Request {
  userId?: string;
}

@Injectable()
export class RolesGuard implements CanActivate {
  constructor(
    private readonly reflector: Reflector,
    private readonly prisma: PrismaService,
  ) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const requiredRoles =
      this.reflector.getAllAndOverride<AppRole[]>(ROLES_KEY, [
        context.getHandler(),
        context.getClass(),
      ]) ?? [];
    if (requiredRoles.length === 0) return true;

    const request = context.switchToHttp().getRequest<AuthenticatedRequest>();
    if (!request.userId) {
      throw new UnauthorizedException('Authentication required');
    }

    const user = await this.prisma.withUserContext(request.userId, () =>
      this.prisma.user.findUnique({
        where: { id: request.userId },
        select: { role: true },
      }),
    );
    if (!user || !requiredRoles.some((role) => role === user.role)) {
      throw new ForbiddenException('Insufficient permissions');
    }
    return true;
  }
}
