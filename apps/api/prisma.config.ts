import { defineConfig, env } from 'prisma/config';
import { selectDatabaseUrl } from './src/config/environment.validation.js';

export default defineConfig({
  schema: 'prisma/schema.prisma',
  migrations: {
    path: 'prisma/migrations',
  },
  datasource: {
    url:
      process.env.MIGRATION_DATABASE_URL?.trim() ||
      selectDatabaseUrl(process.env) ||
      env('DATABASE_URL'),
  },
});
