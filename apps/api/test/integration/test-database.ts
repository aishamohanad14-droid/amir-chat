import { PrismaPg } from '@prisma/adapter-pg';
import { PrismaClient } from '@prisma/client';
import { getIntegrationTestEnvironment } from '../test-environment.js';

export interface TestDatabaseIdentity {
  databaseName: string;
  userName: string;
  sessionUser: string;
  databaseOwner: string;
  canConnectDatabase: boolean;
  isBootstrapMember: boolean;
  isSuperuser: boolean;
  canCreateDatabase: boolean;
  canCreateRole: boolean;
  canReplicate: boolean;
  canBypassRls: boolean;
  databases: Array<{
    name: string;
    canConnect: boolean;
    publicCanConnect: boolean;
  }>;
}

export async function connectToTestDatabase(): Promise<PrismaClient> {
  const { databaseUrl } = getIntegrationTestEnvironment(process.env);
  const client = new PrismaClient({
    adapter: new PrismaPg({
      connectionString: databaseUrl,
      connectionTimeoutMillis: 5000,
    }),
  });
  await client.$connect();
  return client;
}

export async function verifyTestDatabaseIdentity(
  client: PrismaClient,
): Promise<TestDatabaseIdentity> {
  const expected = getIntegrationTestEnvironment(process.env);
  const identities = await client.$queryRaw<TestDatabaseIdentity[]>`
    SELECT
      current_database() AS "databaseName",
      current_user AS "userName",
      session_user AS "sessionUser",
      (
        SELECT pg_get_userbyid(database.datdba)
        FROM pg_database AS database
        WHERE database.datname = current_database()
      ) AS "databaseOwner",
      has_database_privilege(
        current_user,
        current_database(),
        'CONNECT'
      ) AS "canConnectDatabase",
      pg_has_role(current_user, 'b0_bootstrap', 'MEMBER') AS "isBootstrapMember",
      role.rolsuper AS "isSuperuser",
      role.rolcreatedb AS "canCreateDatabase",
      role.rolcreaterole AS "canCreateRole",
      role.rolreplication AS "canReplicate",
      role.rolbypassrls AS "canBypassRls",
      COALESCE(
        (
          SELECT json_agg(
            json_build_object(
              'name', database.datname,
              'canConnect', has_database_privilege(
                current_user,
                database.datname,
                'CONNECT'
              ),
              'publicCanConnect', EXISTS (
                SELECT 1
                FROM aclexplode(
                  COALESCE(
                    database.datacl,
                    acldefault('d', database.datdba)
                  )
                ) AS acl
                WHERE acl.grantee = 0
                  AND acl.privilege_type = 'CONNECT'
              )
            )
          )
          FROM pg_database AS database
          WHERE database.datallowconn
        ),
        '[]'::json
      ) AS "databases"
    FROM pg_roles AS role
    WHERE role.rolname = current_user
  `;

  const identity = identities[0];
  if (
    !identity ||
    identity.databaseName !== expected.databaseName ||
    identity.userName !== 'b0_test_app' ||
    identity.sessionUser !== 'b0_test_app' ||
    identity.databaseOwner !== 'b0_bootstrap' ||
    !identity.canConnectDatabase ||
    identity.isBootstrapMember ||
    identity.isSuperuser ||
    identity.canCreateDatabase ||
    identity.canCreateRole ||
    identity.canReplicate ||
    identity.canBypassRls ||
    identity.databases.some(
      (database) =>
        database.publicCanConnect ||
        (database.name !== expected.databaseName && database.canConnect),
    )
  ) {
    throw new Error(
      'Connected PostgreSQL identity or role privileges are not approved',
    );
  }

  return identity;
}
