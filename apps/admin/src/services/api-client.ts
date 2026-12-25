import { createApiClient } from "@amir-chat/api-client";

export const adminApiClient = createApiClient(
  process.env.NEXT_PUBLIC_API_URL ?? "http://localhost:3001",
);