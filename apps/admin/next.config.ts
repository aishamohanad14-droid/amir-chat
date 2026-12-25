import type { NextConfig } from "next";

const apiUrl = new URL(
  process.env.NEXT_PUBLIC_API_URL ?? "http://localhost:3001",
);
if (
  (apiUrl.protocol !== "http:" && apiUrl.protocol !== "https:") ||
  apiUrl.username ||
  apiUrl.password
) {
  throw new Error(
    "NEXT_PUBLIC_API_URL must be an HTTP(S) URL without credentials",
  );
}
const websocketOrigin =
  apiUrl.protocol === "https:" ? `wss://${apiUrl.host}` : `ws://${apiUrl.host}`;
const contentSecurityPolicy = [
  "default-src 'self'",
  "base-uri 'self'",
  "object-src 'none'",
  "frame-ancestors 'none'",
  "form-action 'self'",
  "script-src 'self' 'unsafe-inline'",
  "style-src 'self' 'unsafe-inline'",
  "img-src 'self' data: https:",
  "font-src 'self' data:",
  `connect-src 'self' ${apiUrl.origin} ${websocketOrigin}`,
].join("; ");

const nextConfig: NextConfig = {
  poweredByHeader: false,
  transpilePackages: [
    "@amir-chat/api-client",
    "@amir-chat/shared-types",
    "@amir-chat/design-tokens",
  ],
  /* config options here */
  cacheComponents: true,
  partialPrefetching: true,
  async headers() {
    if (process.env.NODE_ENV !== "production") return [];
    return [
      {
        source: "/:path*",
        headers: [
          { key: "Content-Security-Policy", value: contentSecurityPolicy },
          { key: "X-Content-Type-Options", value: "nosniff" },
          { key: "X-Frame-Options", value: "DENY" },
          { key: "Referrer-Policy", value: "strict-origin-when-cross-origin" },
          { key: "Strict-Transport-Security", value: "max-age=31536000" },
        ],
      },
    ];
  },
  turbopack: {
    rules: {
      "*.css": {
        loaders: ["@tailwindcss/turbopack"],
        as: "*.css",
      },
    },
  },
};

export default nextConfig;
