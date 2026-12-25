import {
  ForbiddenException,
  Injectable,
  OnModuleDestroy,
  OnModuleInit,
} from '@nestjs/common';
import { PrismaPg } from '@prisma/adapter-pg';
import { Prisma, PrismaClient } from '@prisma/client';
import { AsyncLocalStorage } from 'node:async_hooks';
import { selectDatabaseUrl } from '../config/environment.validation.js';

@Injectable()
export class PrismaService
  extends PrismaClient
  implements OnModuleInit, OnModuleDestroy
{
  private readonly transactionContext =
    new AsyncLocalStorage<Prisma.TransactionClient>();

  constructor() {
    const adapter = new PrismaPg({
      connectionString: selectDatabaseUrl(process.env),
    });
    super({ adapter });

    return new Proxy(this, {
      get: (target, property, receiver) => {
        const transaction = this.transactionContext.getStore();
        if (transaction && property === '$transaction') {
          return (
            operation:
              | ((transaction: Prisma.TransactionClient) => unknown)
              | Prisma.PrismaPromise<unknown>[],
          ) => {
            if (typeof operation === 'function') return operation(transaction);
            return Promise.all(operation);
          };
        }
        if (
          transaction &&
          typeof property === 'string' &&
          property in transaction
        ) {
          return transaction[property as keyof Prisma.TransactionClient];
        }
        return Reflect.get(target, property, receiver);
      },
    });
  }

  withUserContext<T>(userId: string, operation: () => Promise<T>): Promise<T> {
    return this.withRlsSettings({ 'app.current_user_id': userId }, operation);
  }

  withAdminContext<T>(userId: string, operation: () => Promise<T>): Promise<T> {
    return this.withRlsSettings({ 'app.current_user_id': userId }, async () => {
      const user = await this.user.findUnique({
        where: { id: userId },
        select: { role: true },
      });
      if (user?.role !== 'ADMIN') {
        throw new ForbiddenException('Insufficient permissions');
      }

      const transaction = this.transactionContext.getStore();
      if (!transaction) {
        throw new Error('Admin context requires an active transaction');
      }
      await transaction.$queryRaw`
          SELECT set_config('app.admin_access', 'on', true)
        `;
      return operation();
    });
  }

  withAuthContext<T>(
    action: 'login' | 'register' | 'refresh' | 'google',
    operation: () => Promise<T>,
  ): Promise<T> {
    return this.withRlsSettings({ 'app.auth_action': action }, operation);
  }

  async setCurrentUserId(userId: string): Promise<void> {
    const transaction = this.transactionContext.getStore();
    if (!transaction) {
      throw new Error(
        'Authenticated user context requires an active transaction',
      );
    }
    await transaction.$queryRaw`
      SELECT set_config('app.current_user_id', ${userId}, true)
    `;
  }

  async setGoogleSubject(subject: string): Promise<void> {
    const transaction = this.transactionContext.getStore();
    if (!transaction) {
      throw new Error(
        'Google authentication context requires an active transaction',
      );
    }
    await transaction.$queryRaw`
      SELECT set_config('app.google_subject', ${subject}, true)
    `;
  }

  private async withRlsSettings<T>(
    settings: Record<string, string>,
    operation: () => Promise<T>,
  ): Promise<T> {
    if (this.transactionContext.getStore()) {
      throw new Error('Cannot start a nested RLS context');
    }

    return this.$transaction(async (transaction) => {
      for (const [name, value] of Object.entries(settings)) {
        await transaction.$queryRaw`
          SELECT set_config(${name}, ${value}, true)
        `;
      }
      return this.transactionContext.run(transaction, operation);
    });
  }

  async onModuleInit(): Promise<void> {
    if (process.env.NODE_ENV?.trim().toLowerCase() !== 'production') return;

    const roles = await this.$queryRaw<
      { isSuperuser: boolean; bypassesRls: boolean }[]
    >`
      SELECT rolsuper AS "isSuperuser", rolbypassrls AS "bypassesRls"
      FROM pg_roles
      WHERE rolname = current_user
    `;
    if (roles.length !== 1 || roles[0].isSuperuser || roles[0].bypassesRls) {
      throw new Error(
        'Production DATABASE_URL must use a non-superuser NOBYPASSRLS role',
      );
    }

    const protectedTables = await this.$queryRaw<
      { tableName: string; enabled: boolean; forced: boolean }[]
    >`
      SELECT c.relname AS "tableName",
        c.relrowsecurity AS "enabled",
        c.relforcerowsecurity AS "forced"
      FROM pg_class AS c
      JOIN pg_namespace AS n ON n.oid = c.relnamespace
      WHERE n.nspname = current_schema()
        AND c.relname = ANY(${[
          'User',
          'PublicProfile',
          'CoinTransaction',
          'Conversation',
          'ChatMessage',
          'RoomSeat',
          'RoomBan',
          'Room',
          'VipSubscription',
          'NobilitySubscription',
          'FriendRequest',
          'Friendship',
          'UserBlock',
          'DirectConversation',
          'DirectMessage',
          'AppNotification',
          'UserPresence',
          'GiftTransaction',
        ]}::text[])
    `;
    if (
      protectedTables.length !== 18 ||
      protectedTables.some((table) => !table.enabled || !table.forced)
    ) {
      throw new Error(
        'Production database is missing forced RLS on required tables; apply API migrations',
      );
    }
  }

  async onModuleDestroy() {
    await this.$disconnect();
  }
}
