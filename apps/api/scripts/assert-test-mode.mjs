import { pathToFileURL } from 'node:url';

export function assertTestMode(environment = process.env) {
  if (environment.NODE_ENV !== 'test') {
    throw new Error('API tests require NODE_ENV=test exactly');
  }

  for (const name of [
    'DATABASE_URL',
    'REDIS_URL',
    'TEST_DATABASE_URL',
    'TEST_REDIS_URL',
  ]) {
    if (environment[name] !== undefined) {
      throw new Error(`${name} must not be set for service-free API tests`);
    }
  }
}

if (
  process.argv[1] &&
  import.meta.url === pathToFileURL(process.argv[1]).href
) {
  try {
    assertTestMode();
  } catch (error) {
    process.stderr.write(
      `${error instanceof Error ? error.message : 'API test environment rejected'}\n`,
    );
    process.exitCode = 1;
  }
}
