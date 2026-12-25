import { Pool } from 'pg';

const handle = process.env.INITIAL_ADMIN_HANDLE?.trim();
const confirmation = process.env.ADMIN_BOOTSTRAP_CONFIRM;
const databaseUrl = process.env.MIGRATION_DATABASE_URL;

if (process.env.NODE_ENV === 'test') {
  throw new Error('Admin bootstrap is not available in test mode');
}
if (!handle || !/^@[a-zA-Z0-9_.-]{2,30}$/.test(handle)) {
  throw new Error('Set INITIAL_ADMIN_HANDLE to an existing account handle');
}
if (confirmation !== 'YES_CREATE_FIRST_ADMIN') {
  throw new Error(
    'Set ADMIN_BOOTSTRAP_CONFIRM=YES_CREATE_FIRST_ADMIN to confirm the one-time bootstrap',
  );
}
if (!databaseUrl) {
  throw new Error('MIGRATION_DATABASE_URL is required for admin bootstrap');
}

const pool = new Pool({ connectionString: databaseUrl, max: 1 });
const client = await pool.connect();

try {
  await client.query('BEGIN');
  await client.query('SELECT pg_advisory_xact_lock(hashtext($1))', [
    'amir-chat-first-admin-bootstrap',
  ]);
  await client.query(
    "SELECT set_config('app.auth_action', 'login', true)",
  );

  const { rows: admins } = await client.query(
    `SELECT COUNT(*)::int AS count
     FROM "User"
     WHERE "role" = 'ADMIN'`,
  );
  if (admins[0].count !== 0) {
    throw new Error('An admin already exists; bootstrap is one-time only');
  }

  const { rows: profiles } = await client.query(
    'SELECT "id" FROM "PublicProfile" WHERE "handle" = $1',
    [handle],
  );
  if (profiles.length !== 1) {
    throw new Error('No existing account matches INITIAL_ADMIN_HANDLE');
  }

  const userId = profiles[0].id;
  await client.query(
    "SELECT set_config('app.current_user_id', $1, true)",
    [userId],
  );
  await client.query(
    "SELECT set_config('app.role_management', 'on', true)",
  );
  const result = await client.query(
    `UPDATE "User"
     SET "role" = 'ADMIN'::"UserRole", "updatedAt" = NOW()
     WHERE "id" = $1 AND "role" = 'USER'
     RETURNING "id"`,
    [userId],
  );
  if (result.rowCount !== 1) {
    throw new Error('Account role was not changed; verify its current status');
  }

  await client.query('COMMIT');
  console.log(`Bootstrapped the first admin account: ${handle}`);
} catch (error) {
  await client.query('ROLLBACK');
  throw error;
} finally {
  client.release();
  await pool.end();
}
