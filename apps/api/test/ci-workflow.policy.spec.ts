import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { describe, expect, it } from 'vitest';

const workflowPath = fileURLToPath(
  new URL('../../../.github/workflows/ci.yml', import.meta.url),
);
const workflow = readFileSync(workflowPath, 'utf8');
const workflowLines = workflow.split(/\r?\n/);

describe('GitHub Actions CI policy', () => {
  it('grants only top-level contents read permission', () => {
    const declarations = [
      ...workflow.matchAll(/^([ \t]*)permissions[ \t]*:/gm),
    ];
    expect(declarations.map((match) => match[1])).toEqual(['']);

    const permissionBlock = workflow.match(
      /^permissions:\r?\n((?: {2}[^\r\n]*\r?\n)+)/m,
    );
    expect(permissionBlock?.[1].trimEnd()).toBe('  contents: read');
  });

  it('preserves push and pull request triggers without manual dispatch', () => {
    const triggerBlock = workflow.match(/^on:\r?\n((?: {2}[^\r\n]*\r?\n)+)/m);
    expect(triggerBlock?.[1].trimEnd().split(/\r?\n/)).toEqual([
      '  push:',
      '  pull_request:',
    ]);
    expect(workflow).not.toMatch(/^[ \t]*workflow_dispatch:/m);
  });

  it('sets a bounded timeout for the Ubuntu integration job', () => {
    const jobStart = workflowLines.indexOf('  api-postgres-integration:');
    expect(jobStart).toBeGreaterThanOrEqual(0);

    const nextJob = workflowLines.findIndex(
      (line, index) => index > jobStart && /^  [\w-]+:\s*$/.test(line),
    );
    const jobLines = workflowLines.slice(
      jobStart,
      nextJob === -1 ? undefined : nextJob,
    );
    expect(jobLines).toContain('    timeout-minutes: 30');
  });
});
