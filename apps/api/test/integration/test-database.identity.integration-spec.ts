import { beforeAll, describe, expect, it } from 'vitest';
import {
  connectToTestDatabase,
  verifyTestDatabaseIdentity,
  type TestDatabaseIdentity,
} from './test-database.js';
import { getIntegrationTestEnvironment } from '../test-environment.js';

describe('isolated PostgreSQL identity', () => {
  let identity: TestDatabaseIdentity;

  beforeAll(async () => {
    const client = await connectToTestDatabase();
    try {
      identity = await verifyTestDatabaseIdentity(client);
    } finally {
      await client.$disconnect();
    }
  });

  it('uses the unique run database and restricted application role', () => {
    const expected = getIntegrationTestEnvironment(process.env);
    expect(identity.databaseName).toBe(expected.databaseName);
    expect(identity.userName).toBe('b0_test_app');
    expect(identity.sessionUser).toBe('b0_test_app');
    expect(identity.databaseOwner).toBe('b0_bootstrap');
    expect(identity.canConnectDatabase).toBe(true);
    expect(identity.isBootstrapMember).toBe(false);
    expect(identity.isSuperuser).toBe(false);
    expect(identity.canCreateDatabase).toBe(false);
    expect(identity.canCreateRole).toBe(false);
    expect(identity.canReplicate).toBe(false);
    expect(identity.canBypassRls).toBe(false);
  });

  it('has no PUBLIC CONNECT grants and cannot connect outside this run', () => {
    expect(
      identity.databases.every((database) => !database.publicCanConnect),
    ).toBe(true);
    expect(
      identity.databases
        .filter((database) => database.name !== identity.databaseName)
        .every((database) => !database.canConnect),
    ).toBe(true);
  });
});
