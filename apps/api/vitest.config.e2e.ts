import { defineConfig } from 'vitest/config';

export default defineConfig({
  resolve: { tsconfigPaths: true },
  test: {
    globals: true,
    root: './',
    setupFiles: ['./test/test-safety.setup.ts'],
    include: ['**/*.e2e-spec.ts'],
    hookTimeout: 30000,
    testTimeout: 30000,
  },
});
