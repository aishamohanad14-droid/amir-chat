import {
  connectToTestDatabase,
  verifyTestDatabaseIdentity,
} from './test-database.js';

const client = await connectToTestDatabase();
try {
  await verifyTestDatabaseIdentity(client);
} finally {
  await client.$disconnect();
}
