import { defineConfig } from 'vitest/config';

export default defineConfig({
  resolve: { tsconfigPaths: true },
  test: {
    globals: true,
    root: './',
    setupFiles: ['./test/integration/setup.ts'],
    include: ['test/integration/**/*.integration-spec.ts'],
    hookTimeout: 30000,
    testTimeout: 30000,
  },
});
