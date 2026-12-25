import type {
  HealthResponse,
  LivenessResponse,
  ReadinessResponse,
} from "@amir-chat/shared-types";

export interface ApiHealthClient {
  getHealth(): Promise<HealthResponse>;
  getLiveness(): Promise<LivenessResponse>;
  getReadiness(): Promise<ReadinessResponse>;
}

export interface ApiUser {
  id: string;
  handle: string;
  displayName: string;
  avatarUrl?: string | null;
  bio?: string;
  coinBalance?: number;
  trialGranted?: boolean;
}

export interface AuthResponse {
  token: string;
  accessToken: string;
  refreshToken: string;
  user: ApiUser;
}

export interface ApiValidationError {
  field: string;
  code: string;
  message: string;
}

export interface RoomSummary {
  id: string;
  title: string;
  description: string;
  category: string;
  coverUrl?: string | null;
  imageUrl?: string | null;
  isLive: boolean;
  createdAt: string;
  host: {
    id: string;
    handle: string;
    displayName: string;
    avatarUrl?: string | null;
  };
}

export interface AdminOverview {
  users: number;
  rooms: number;
  liveRooms: number;
}

export interface AdminUser {
  id: string;
  handle: string;
  displayName: string;
  avatarUrl?: string | null;
  createdAt: string;
  user: {
    role: "USER" | "ADMIN";
    coinBalance: number;
    createdAt: string;
    isBanned: boolean;
  };
}

export type AdminRoom = RoomSummary;

export class ApiError extends Error {
  constructor(
    message: string,
    readonly status: number,
    readonly validationErrors: ApiValidationError[] = [],
  ) {
    super(message);
    this.name = "ApiError";
  }
}

function readValidationErrors(payload: unknown): ApiValidationError[] {
  if (
    typeof payload !== "object" ||
    payload === null ||
    !("validationErrors" in payload) ||
    !Array.isArray(payload.validationErrors)
  ) {
    return [];
  }

  return payload.validationErrors.filter(
    (item): item is ApiValidationError =>
      typeof item === "object" &&
      item !== null &&
      "field" in item &&
      typeof item.field === "string" &&
      "code" in item &&
      typeof item.code === "string" &&
      "message" in item &&
      typeof item.message === "string",
  );
}

export interface ApiClient extends ApiHealthClient {
  login(input: { handle: string; password: string }): Promise<AuthResponse>;
  register(input: {
    handle: string;
    displayName: string;
    password: string;
  }): Promise<AuthResponse>;
  me(token: string): Promise<ApiUser>;
  logout(token: string): Promise<{ loggedOut: boolean }>;
  rooms(token: string): Promise<RoomSummary[]>;
  adminOverview(token: string): Promise<AdminOverview>;
  adminUsers(token: string): Promise<AdminUser[]>;
  adminRooms(token: string): Promise<AdminRoom[]>;
  setAdminUserBanned(
    token: string,
    userId: string,
    banned: boolean,
  ): Promise<{ userId: string; banned: boolean; changed: boolean }>;
  closeAdminRoom(
    token: string,
    roomId: string,
  ): Promise<{ roomId: string; closed: boolean; liveKitClosed: boolean }>;
}

export function createApiClient(baseUrl: string): ApiClient {
  const root = baseUrl.replace(/\/+$/, "");

  async function request<T>(
    path: string,
    options: {
      method?: string;
      token?: string;
      body?: unknown;
    } = {},
  ): Promise<T> {
    const response = await fetch(`${root}${path}`, {
      method: options.method ?? "GET",
      cache: "no-store",
      credentials: "omit",
      headers: {
        ...(options.body === undefined
          ? {}
          : { "Content-Type": "application/json" }),
        ...(options.token ? { Authorization: `Bearer ${options.token}` } : {}),
      },
      ...(options.body === undefined
        ? {}
        : { body: JSON.stringify(options.body) }),
    });

    const payload: unknown = await response.json().catch(() => null);
    if (!response.ok) {
      const messageValue =
        typeof payload === "object" &&
        payload !== null &&
        "message" in payload &&
        (typeof payload.message === "string" ||
          (Array.isArray(payload.message) &&
            payload.message.every((item) => typeof item === "string")))
          ? payload.message
          : `API request failed with status ${response.status}`;
      const message = Array.isArray(messageValue)
        ? messageValue.join("\n")
        : messageValue;
      throw new ApiError(
        message,
        response.status,
        readValidationErrors(payload),
      );
    }

    return payload as T;
  }

  return {
    getHealth: () => request<HealthResponse>("/api/health"),
    getLiveness: () => request<LivenessResponse>("/api/liveness"),
    getReadiness: () => request<ReadinessResponse>("/api/readiness"),
    login: (input) =>
      request<AuthResponse>("/api/auth/login", {
        method: "POST",
        body: input,
      }),
    register: (input) =>
      request<AuthResponse>("/api/auth/register", {
        method: "POST",
        body: input,
      }),
    me: (token) => request<ApiUser>("/api/auth/me", { token }),
    logout: (token) =>
      request<{ loggedOut: boolean }>("/api/auth/session", {
        method: "DELETE",
        token,
      }),
    rooms: (token) => request<RoomSummary[]>("/api/rooms", { token }),
    adminOverview: (token) => request<AdminOverview>("/api/admin", { token }),
    adminUsers: (token) => request<AdminUser[]>("/api/admin/users", { token }),
    adminRooms: (token) => request<AdminRoom[]>("/api/admin/rooms", { token }),
    setAdminUserBanned: (token, userId, banned) =>
      request<{ userId: string; banned: boolean; changed: boolean }>(
        `/api/admin/users/${encodeURIComponent(userId)}/status`,
        { method: "PATCH", token, body: { banned } },
      ),
    closeAdminRoom: (token, roomId) =>
      request<{ roomId: string; closed: boolean; liveKitClosed: boolean }>(
        `/api/admin/rooms/${encodeURIComponent(roomId)}/close`,
        { method: "POST", token },
      ),
  };
}

export function createApiHealthClient(baseUrl: string): ApiHealthClient {
  const client = createApiClient(baseUrl);
  return {
    getHealth: () => client.getHealth(),
    getLiveness: () => client.getLiveness(),
    getReadiness: () => client.getReadiness(),
  };
}
