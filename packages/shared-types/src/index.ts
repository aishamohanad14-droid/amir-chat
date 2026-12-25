export interface HealthResponse {
  status: "ok" | "degraded";
  timestamp: string;
  dependencies: {
    api: "ok";
    postgres: "ok" | "unavailable";
    redis: "ok" | "unavailable";
  };
}

export interface LivenessResponse {
  status: "ok";
  timestamp: string;
}

export interface ReadinessResponse {
  status: "ok" | "degraded";
  timestamp: string;
  dependencies: {
    api: "ok";
    postgres: "ok" | "unavailable";
    redis: "ok" | "unavailable";
  };
}

export interface ApiErrorEnvelope {
  statusCode: number;
  code: string;
  message: string;
  correlationId: string;
  timestamp: string;
  path: string;
  validationErrors?: ValidationErrorDetail[];
}

export interface ValidationErrorDetail {
  field: string;
  code: string;
  message: string;
}
