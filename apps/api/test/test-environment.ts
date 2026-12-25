import {
  validateTestDatabaseEnvironment,
  type TestDatabaseEnvironment,
} from '../src/config/environment.validation.js';

const serviceUrlNames = [
  'DATABASE_URL',
  'REDIS_URL',
  'TEST_DATABASE_URL',
  'TEST_REDIS_URL',
] as const;

export function assertServiceFreeTestEnvironment(
  environment: NodeJS.ProcessEnv,
): void {
  if (environment.NODE_ENV !== 'test') {
    throw new Error('Tests require NODE_ENV=test exactly');
  }

  for (const name of serviceUrlNames) {
    if (environment[name] !== undefined) {
      throw new Error(`${name} must not be set for service-free tests`);
    }
  }
}

export function getIntegrationTestEnvironment(
  environment: NodeJS.ProcessEnv,
): TestDatabaseEnvironment {
  return validateTestDatabaseEnvironment(environment);
}
