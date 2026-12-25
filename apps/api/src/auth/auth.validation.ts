export const AUTH_HANDLE_PATTERN = /^@[a-zA-Z0-9_.-]{2,30}$/;

export function normalizeAuthHandle(value: unknown): unknown {
  if (typeof value !== 'string') return value;
  const handle = value.trim();
  return handle.startsWith('@') ? handle : `@${handle}`;
}
