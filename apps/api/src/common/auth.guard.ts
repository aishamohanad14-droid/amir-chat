import {
  CanActivate,
  ExecutionContext,
  Injectable,
  UnauthorizedException,
} from '@nestjs/common';
import { createHash } from 'node:crypto';
import type { Socket } from 'socket.io';
import { PrismaService } from '../database/prisma.service.js';

@Injectable()
export class AuthGuard implements CanActivate {
  constructor(private readonly prisma: PrismaService) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    if (context.getType() === 'ws') {
      const client = context.switchToWs().getClient<Socket>();
      const token = this.getSocketToken(client);
      if (!token) {
        throw new UnauthorizedException('Authentication required');
      }
      client.data.userId = await this.authenticateToken(token);
      return true;
    }

    const request = context.switchToHttp().getRequest<{
      headers: Record<string, string | string[] | undefined>;
      userId?: string;
    }>();
    const authorization = request.headers.authorization;
    const token =
      typeof authorization === 'string' &&
      authorization.toLowerCase().startsWith('bearer ')
        ? authorization.slice(7).trim()
        : '';
    if (!token) {
      throw new UnauthorizedException('Authentication required');
    }
    request.userId = await this.authenticateToken(token);
    return true;
  }

  async authenticateToken(token: string): Promise<string> {
    if (!token) {
      throw new UnauthorizedException('Authentication required');
    }
    const tokenHash = createHash('sha256').update(token).digest('hex');
    const session = await this.prisma.session.findFirst({
      where: { tokenHash, expiresAt: { gt: new Date() } },
      select: { userId: true },
    });
    if (!session) {
      throw new UnauthorizedException('Session expired');
    }
    const user = await this.prisma.withUserContext(session.userId, () =>
      this.prisma.user.findUnique({
        where: { id: session.userId },
        select: { isBanned: true },
      }),
    );
    if (!user || user.isBanned) {
      throw new UnauthorizedException('Account is unavailable');
    }
    return session.userId;
  }

  private getSocketToken(client: Socket): string | null {
    const auth = client.handshake.auth;
    if (
      auth &&
      typeof auth === 'object' &&
      typeof auth.token === 'string' &&
      auth.token.trim()
    ) {
      return auth.token.trim();
    }
    const authorization = client.handshake.headers.authorization;
    if (typeof authorization !== 'string') return null;
    const match = /^Bearer\s+(.+)$/i.exec(authorization);
    return match?.[1]?.trim() || null;
  }
}
