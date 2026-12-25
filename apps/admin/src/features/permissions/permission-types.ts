export type PermissionAction = "view" | "create" | "update" | "moderate";

export type PermissionResource =
  | "users"
  | "rooms"
  | "messaging"
  | "reports"
  | "uploads";

export interface PermissionDescriptor {
  resource: PermissionResource;
  actions: readonly PermissionAction[];
}
