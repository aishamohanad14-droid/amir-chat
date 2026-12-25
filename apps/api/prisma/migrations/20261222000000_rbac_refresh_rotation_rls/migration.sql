CREATE TYPE "UserRole" AS ENUM ('USER', 'ADMIN');

ALTER TABLE "User"
ADD COLUMN "role" "UserRole" NOT NULL DEFAULT 'USER';

ALTER TABLE "Session"
ADD COLUMN "refreshTokenHash" TEXT,
ADD COLUMN "refreshExpiresAt" TIMESTAMP(3);

UPDATE "Session"
SET "expiresAt" = LEAST("expiresAt", "createdAt" + INTERVAL '15 minutes');

CREATE UNIQUE INDEX "Session_refreshTokenHash_key"
ON "Session"("refreshTokenHash");

CREATE TABLE "RotatedRefreshToken" (
    "tokenHash" TEXT NOT NULL,
    "userId" TEXT NOT NULL,
    "expiresAt" TIMESTAMP(3) NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "RotatedRefreshToken_pkey" PRIMARY KEY ("tokenHash"),
    CONSTRAINT "RotatedRefreshToken_userId_fkey"
      FOREIGN KEY ("userId") REFERENCES "User"("id")
      ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE INDEX "RotatedRefreshToken_userId_expiresAt_idx"
ON "RotatedRefreshToken"("userId", "expiresAt");

CREATE TABLE "PublicProfile" (
    "id" TEXT NOT NULL,
    "handle" TEXT NOT NULL,
    "displayName" TEXT NOT NULL,
    "avatarUrl" TEXT,
    "bio" TEXT NOT NULL DEFAULT '',
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "PublicProfile_pkey" PRIMARY KEY ("id"),
    CONSTRAINT "PublicProfile_id_fkey"
      FOREIGN KEY ("id") REFERENCES "User"("id")
      ON DELETE CASCADE ON UPDATE CASCADE
);

INSERT INTO "PublicProfile" (
  "id", "handle", "displayName", "avatarUrl", "bio", "createdAt", "updatedAt"
)
SELECT "id", "handle", "displayName", "avatarUrl", "bio", "createdAt", "updatedAt"
FROM "User";

CREATE UNIQUE INDEX "PublicProfile_handle_key"
ON "PublicProfile"("handle");

ALTER TABLE "Room" DROP CONSTRAINT "Room_hostId_fkey";
ALTER TABLE "GiftTransaction" DROP CONSTRAINT "GiftTransaction_senderId_fkey";
ALTER TABLE "GiftTransaction" DROP CONSTRAINT "GiftTransaction_receiverId_fkey";
ALTER TABLE "ChatMessage" DROP CONSTRAINT "ChatMessage_senderId_fkey";

ALTER TABLE "Room"
ADD CONSTRAINT "Room_hostId_fkey"
FOREIGN KEY ("hostId") REFERENCES "PublicProfile"("id")
ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "GiftTransaction"
ADD CONSTRAINT "GiftTransaction_senderId_fkey"
FOREIGN KEY ("senderId") REFERENCES "PublicProfile"("id")
ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "GiftTransaction"
ADD CONSTRAINT "GiftTransaction_receiverId_fkey"
FOREIGN KEY ("receiverId") REFERENCES "PublicProfile"("id")
ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "ChatMessage"
ADD CONSTRAINT "ChatMessage_senderId_fkey"
FOREIGN KEY ("senderId") REFERENCES "PublicProfile"("id")
ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "User"
DROP COLUMN "handle",
DROP COLUMN "displayName",
DROP COLUMN "avatarUrl",
DROP COLUMN "bio";

ALTER TABLE "User" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "User" FORCE ROW LEVEL SECURITY;
CREATE POLICY "User_select_scoped"
ON "User"
FOR SELECT
USING (
  "id" = NULLIF(current_setting('app.current_user_id', true), '')
  OR current_setting('app.auth_action', true) IN ('login', 'register', 'refresh')
);

CREATE POLICY "User_insert_registration"
ON "User"
FOR INSERT
WITH CHECK (
  current_setting('app.auth_action', true) = 'register'
  AND "role" = 'USER'
);

CREATE POLICY "User_update_self"
ON "User"
FOR UPDATE
USING ("id" = NULLIF(current_setting('app.current_user_id', true), ''))
WITH CHECK ("id" = NULLIF(current_setting('app.current_user_id', true), ''));

CREATE FUNCTION prevent_user_role_escalation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  IF NEW."role" IS DISTINCT FROM OLD."role"
    AND current_setting('app.role_management', true) IS DISTINCT FROM 'on'
  THEN
    RAISE EXCEPTION 'User role changes require the role-management context';
  END IF;
  RETURN NEW;
END;
$$;

CREATE TRIGGER "User_prevent_role_escalation"
BEFORE UPDATE OF "role" ON "User"
FOR EACH ROW
EXECUTE FUNCTION prevent_user_role_escalation();

ALTER TABLE "PublicProfile" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "PublicProfile" FORCE ROW LEVEL SECURITY;
CREATE POLICY "PublicProfile_select_authenticated"
ON "PublicProfile"
FOR SELECT
USING (
  NULLIF(current_setting('app.current_user_id', true), '') IS NOT NULL
  OR current_setting('app.auth_action', true) IN ('login', 'register', 'refresh')
);

CREATE POLICY "PublicProfile_insert_self"
ON "PublicProfile"
FOR INSERT
WITH CHECK (
  "id" = NULLIF(current_setting('app.current_user_id', true), '')
  OR current_setting('app.auth_action', true) = 'register'
);

CREATE POLICY "PublicProfile_update_self"
ON "PublicProfile"
FOR UPDATE
USING ("id" = NULLIF(current_setting('app.current_user_id', true), ''))
WITH CHECK ("id" = NULLIF(current_setting('app.current_user_id', true), ''));

ALTER TABLE "CoinTransaction" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "CoinTransaction" FORCE ROW LEVEL SECURITY;
CREATE POLICY "CoinTransaction_select_owner"
ON "CoinTransaction"
FOR SELECT
USING (
  "userId" = NULLIF(current_setting('app.current_user_id', true), '')
  OR current_setting('app.auth_action', true) IN ('login', 'register')
);

CREATE POLICY "CoinTransaction_insert_owner"
ON "CoinTransaction"
FOR INSERT
WITH CHECK (
  "userId" = NULLIF(current_setting('app.current_user_id', true), '')
  OR current_setting('app.auth_action', true) IN ('login', 'register')
);

ALTER TABLE "Conversation" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "Conversation" FORCE ROW LEVEL SECURITY;
CREATE POLICY "Conversation_access_owner_or_room"
ON "Conversation"
FOR SELECT
USING (
  "ownerId" = NULLIF(current_setting('app.current_user_id', true), '')
  OR (
    "kind" = 'ROOM'
    AND NULLIF(current_setting('app.current_user_id', true), '') IS NOT NULL
  )
);

CREATE POLICY "Conversation_insert_owner_or_room"
ON "Conversation"
FOR INSERT
WITH CHECK (
  "ownerId" = NULLIF(current_setting('app.current_user_id', true), '')
  OR (
    "kind" = 'ROOM'
    AND NULLIF(current_setting('app.current_user_id', true), '') IS NOT NULL
  )
);

CREATE POLICY "Conversation_update_owner_or_room"
ON "Conversation"
FOR UPDATE
USING (
  "ownerId" = NULLIF(current_setting('app.current_user_id', true), '')
  OR (
    "kind" = 'ROOM'
    AND NULLIF(current_setting('app.current_user_id', true), '') IS NOT NULL
  )
)
WITH CHECK (
  "ownerId" = NULLIF(current_setting('app.current_user_id', true), '')
  OR (
    "kind" = 'ROOM'
    AND NULLIF(current_setting('app.current_user_id', true), '') IS NOT NULL
  )
);

ALTER TABLE "ChatMessage" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "ChatMessage" FORCE ROW LEVEL SECURITY;
CREATE POLICY "ChatMessage_select_visible_conversation"
ON "ChatMessage"
FOR SELECT
USING (
  EXISTS (
    SELECT 1
    FROM "Conversation" AS conversation
    WHERE conversation."id" = "ChatMessage"."conversationId"
      AND (
        conversation."ownerId" =
          NULLIF(current_setting('app.current_user_id', true), '')
        OR (
          conversation."kind" = 'ROOM'
          AND NULLIF(current_setting('app.current_user_id', true), '') IS NOT NULL
        )
      )
  )
);

CREATE POLICY "ChatMessage_insert_as_self"
ON "ChatMessage"
FOR INSERT
WITH CHECK (
  "senderId" = NULLIF(current_setting('app.current_user_id', true), '')
  AND EXISTS (
    SELECT 1
    FROM "Conversation" AS conversation
    WHERE conversation."id" = "ChatMessage"."conversationId"
      AND (
        conversation."ownerId" =
          NULLIF(current_setting('app.current_user_id', true), '')
        OR (
          conversation."kind" = 'ROOM'
          AND NULLIF(current_setting('app.current_user_id', true), '') IS NOT NULL
        )
      )
  )
);
