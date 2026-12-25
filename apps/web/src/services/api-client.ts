import { createApiClient } from "@amir-chat/api-client";

export const webApiClient = createApiClient(
  process.env.NEXT_PUBLIC_API_URL ?? "http://localhost:3001",
);