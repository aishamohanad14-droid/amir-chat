export type EnvironmentName = 'development' | 'test' | 'production';

export interface EnvironmentConfig {
  nodeEnv: EnvironmentName;
  apiHost: string;
  apiPort: number;
  trustLocalProxy: boolean;
  corsOrigins: string[];
  swaggerEnabled: boolean;
  databaseUrl?: string;
  redisUrl?: string;
}

export class EnvironmentValidationError extends Error {
  constructor(message: string) {
    super(message);
    this.name = 'EnvironmentValidationError';
  }
}

export interface TestDatabaseEnvironment {
  runId: string;
  databaseName: string;
  databaseUrl: string;
}

const TEST_RUN_ID_PATTERN = /^amir-b0-([a-f0-9]{32})$/;
const TEST_DATABASE_USER = 'b0_test_app';
const DEFAULT_API_HOST = '127.0.0.1';

function parseApiHost(
  value: string | undefined,
  nodeEnv: EnvironmentName,
): string {
  const host = value?.trim() || DEFAULT_API_HOST;
  if (host === DEFAULT_API_HOST) return host;
  if (nodeEnv === 'development' && host === '0.0.0.0') return host;

  const parts = host.split('.');
  const octets = parts.map(Number);
  const isPrivateIpv4 =
    parts.length === 4 &&
    octets.every(
      (octet, index) =>
        /^\d{1,3}$/.test(parts[index] ?? '') &&
        Number.isInteger(octet) &&
        octet >= 0 &&
        octet <= 255 &&
        String(octet) === parts[index],
    ) &&
    (octets[0] === 10 ||
      (octets[0] === 172 && octets[1] >= 16 && octets[1] <= 31) ||
      (octets[0] === 192 && octets[1] === 168));

  if (nodeEnv !== 'development' || !isPrivateIpv4) {
    throw new EnvironmentValidationError(
      'API_HOST must be 127.0.0.1, 0.0.0.0, or a private IPv4 address in development',
    );
  }
  return host;
}

function parsePort(value: string | undefined): number {
  if (value === undefined || value.trim() === '') {
    return 3001;
  }

  if (!/^\d+$/.test(value.trim())) {
    throw new EnvironmentValidationError('API_PORT must be an integer');
  }

  const port = Number(value);
  if (!Number.isInteger(port) || port < 1 || port > 65535) {
    throw new EnvironmentValidationError(
      'API_PORT must be between 1 and 65535',
    );
  }
  return port;
}

function parseTrustLocalProxy(value: string | undefined): boolean {
  if (value === undefined || value.trim() === '' || value.trim() === 'false') {
    return false;
  }
  if (value.trim() === 'true') return true;
  throw new EnvironmentValidationError(
    'TRUST_LOCAL_PROXY must be true or false',
  );
}

function parseNodeEnv(value: string | undefined): EnvironmentName {
  const normalized = (value ?? 'development').trim().toLowerCase();
  if (normalized === 'test' && value !== 'test') {
    throw new EnvironmentValidationError(
      'NODE_ENV must be exactly test when running tests',
    );
  }
  if (
    normalized !== 'development' &&
    normalized !== 'test' &&
    normalized !== 'production'
  ) {
    throw new EnvironmentValidationError(
      'NODE_ENV must be development, test, or production',
    );
  }
  return normalized;
}

export function validateEnvironment(
  environment: NodeJS.ProcessEnv,
): EnvironmentConfig {
  const nodeEnv = parseNodeEnv(environment.NODE_ENV);
  const apiHost = parseApiHost(environment.API_HOST, nodeEnv);
  const apiPort = parsePort(environment.API_PORT);
  const trustLocalProxy = parseTrustLocalProxy(environment.TRUST_LOCAL_PROXY);
  const databaseUrl = environment.DATABASE_URL?.trim();
  const redisUrl = environment.REDIS_URL?.trim();

  if (nodeEnv === 'test') {
    if (environment.DATABASE_URL !== undefined) {
      throw new EnvironmentValidationError(
        'DATABASE_URL must not be set in test mode',
      );
    }
    if (environment.REDIS_URL !== undefined) {
      throw new EnvironmentValidationError(
        'REDIS_URL must not be set in test mode',
      );
    }
  }

  let corsOrigins: string[] = [];
  if (nodeEnv === 'production') {
    const raw = environment.CORS_ORIGINS?.trim();
    if (!raw) {
      throw new EnvironmentValidationError(
        'CORS_ORIGINS is required in production',
      );
    }
    corsOrigins = parseCorsOrigins(raw);
  } else if (environment.CORS_ORIGINS?.trim()) {
    corsOrigins = parseCorsOrigins(environment.CORS_ORIGINS);
  } else {
    corsOrigins = ['http://localhost:3000', 'http://localhost:3002'];
  }

  if (nodeEnv === 'production') {
    if (!databaseUrl) {
      throw new EnvironmentValidationError(
        'DATABASE_URL is required in production',
      );
    }
    if (!redisUrl) {
      throw new EnvironmentValidationError(
        'REDIS_URL is required in production',
      );
    }
  }

  if (environment.DATABASE_URL && !isSafeDatabaseUrl(databaseUrl)) {
    throw new EnvironmentValidationError('DATABASE_URL is invalid');
  }
  if (environment.REDIS_URL && !isSafeRedisUrl(redisUrl)) {
    throw new EnvironmentValidationError('REDIS_URL is invalid');
  }

  let swaggerEnabled =
    environment.SWAGGER_ENABLED?.trim().toLowerCase() === 'true';
  if (nodeEnv === 'production') {
    if (swaggerEnabled) {
      throw new EnvironmentValidationError(
        'Swagger must remain disabled in production unless explicitly reviewed',
      );
    }
  } else if (environment.SWAGGER_ENABLED === undefined) {
    swaggerEnabled = true;
  }

  return {
    nodeEnv,
    apiHost,
    apiPort,
    trustLocalProxy,
    corsOrigins,
    swaggerEnabled,
    databaseUrl,
    redisUrl,
  };
}

export function validateTestDatabaseEnvironment(
  environment: NodeJS.ProcessEnv,
): TestDatabaseEnvironment {
  if (environment.NODE_ENV !== 'test') {
    throw new EnvironmentValidationError(
      'NODE_ENV must be exactly test for database integration tests',
    );
  }
  if (environment.DATABASE_URL !== undefined) {
    throw new EnvironmentValidationError(
      'DATABASE_URL is forbidden for database integration tests',
    );
  }
  if (environment.REDIS_URL !== undefined) {
    throw new EnvironmentValidationError(
      'REDIS_URL is forbidden for database integration tests',
    );
  }
  if (environment.TEST_REDIS_URL !== undefined) {
    throw new EnvironmentValidationError(
      'Redis integration is not enabled in B0',
    );
  }

  const runId = environment.TEST_RUN_ID;
  const match = runId ? TEST_RUN_ID_PATTERN.exec(runId) : null;
  if (!runId || !match) {
    throw new EnvironmentValidationError('TEST_RUN_ID is invalid');
  }

  const databaseName = `b0_${match[1]}`;
  if (environment.TEST_DATABASE_NAME !== databaseName) {
    throw new EnvironmentValidationError(
      'TEST_DATABASE_NAME does not match TEST_RUN_ID',
    );
  }

  const rawUrl = environment.TEST_DATABASE_URL;
  if (!rawUrl) {
    throw new EnvironmentValidationError(
      'TEST_DATABASE_URL is required for database integration tests',
    );
  }

  let parsed: URL;
  try {
    parsed = new URL(rawUrl);
  } catch {
    throw new EnvironmentValidationError('TEST_DATABASE_URL is invalid');
  }

  if (
    (parsed.protocol !== 'postgres:' && parsed.protocol !== 'postgresql:') ||
    parsed.hostname !== 'postgres' ||
    parsed.port !== '5432' ||
    parsed.username !== TEST_DATABASE_USER ||
    !parsed.password ||
    parsed.pathname !== `/${databaseName}` ||
    parsed.search ||
    parsed.hash
  ) {
    throw new EnvironmentValidationError(
      'TEST_DATABASE_URL does not match the approved isolated test target',
    );
  }

  return { runId, databaseName, databaseUrl: rawUrl };
}

export function selectDatabaseUrl(
  environment: NodeJS.ProcessEnv,
): string | undefined {
  const normalizedNodeEnv = environment.NODE_ENV?.trim().toLowerCase();
  if (normalizedNodeEnv === 'test') {
    return validateTestDatabaseEnvironment(environment).databaseUrl;
  }
  if (environment.TEST_DATABASE_URL !== undefined) {
    throw new EnvironmentValidationError(
      'TEST_DATABASE_URL may only be used with exact NODE_ENV=test',
    );
  }
  return environment.DATABASE_URL;
}

export function parseCorsOrigins(raw: string): string[] {
  const origins = raw
    .split(',')
    .map((origin) => origin.trim())
    .filter((origin) => origin.length > 0);

  if (origins.length === 0) {
    throw new EnvironmentValidationError(
      'CORS_ORIGINS must contain at least one origin',
    );
  }

  const unique = new Set<string>();
  for (const origin of origins) {
    let parsed: URL;
    try {
      parsed = new URL(origin);
    } catch {
      throw new EnvironmentValidationError(
        'CORS_ORIGINS contains an invalid origin',
      );
    }

    if (parsed.username || parsed.password) {
      throw new EnvironmentValidationError(
        'CORS_ORIGINS contains an invalid origin',
      );
    }

    if (parsed.protocol !== 'http:' && parsed.protocol !== 'https:') {
      throw new EnvironmentValidationError(
        'CORS_ORIGINS contains an invalid origin',
      );
    }

    if (
      origin.includes('*') ||
      parsed.pathname !== '/' ||
      parsed.search ||
      parsed.hash
    ) {
      throw new EnvironmentValidationError(
        'CORS_ORIGINS must not contain wildcards or paths',
      );
    }

    const normalized = parsed.origin;
    if (parsed.origin === 'null') {
      throw new EnvironmentValidationError(
        'CORS_ORIGINS must not contain the null origin',
      );
    }
    unique.add(normalized);
  }

  return [...unique];
}

function isSafeDatabaseUrl(value: string | undefined): boolean {
  if (!value) {
    return true;
  }
  try {
    const parsed = new URL(value);
    return parsed.protocol === 'postgres:' || parsed.protocol === 'postgresql:';
  } catch {
    return false;
  }
}

function isSafeRedisUrl(value: string | undefined): boolean {
  if (!value) {
    return true;
  }
  try {
    const parsed = new URL(value);
    return parsed.protocol === 'redis:' || parsed.protocol === 'rediss:';
  } catch {
    return false;
  }
}
