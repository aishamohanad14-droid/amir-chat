ALTER TABLE "Room"
ADD COLUMN "seatCount" INTEGER NOT NULL DEFAULT 15,
ADD CONSTRAINT "Room_seatCount_range_check"
CHECK ("seatCount" BETWEEN 1 AND 25);

CREATE TABLE "RoomSeat" (
  "roomId" TEXT NOT NULL,
  "seatIndex" INTEGER NOT NULL,
  "userId" TEXT NOT NULL,
  "isMuted" BOOLEAN NOT NULL DEFAULT false,
  "joinedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "RoomSeat_pkey" PRIMARY KEY ("roomId", "seatIndex"),
  CONSTRAINT "RoomSeat_seatIndex_nonnegative_check" CHECK ("seatIndex" >= 0),
  CONSTRAINT "RoomSeat_roomId_fkey"
    FOREIGN KEY ("roomId") REFERENCES "Room"("id")
    ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "RoomSeat_userId_fkey"
    FOREIGN KEY ("userId") REFERENCES "PublicProfile"("id")
    ON DELETE CASCADE ON UPDATE CASCADE
);
CREATE UNIQUE INDEX "RoomSeat_roomId_userId_key"
ON "RoomSeat"("roomId", "userId");
CREATE INDEX "RoomSeat_userId_idx"
ON "RoomSeat"("userId");

CREATE TABLE "RoomBan" (
  "roomId" TEXT NOT NULL,
  "userId" TEXT NOT NULL,
  "reason" VARCHAR(240),
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "RoomBan_pkey" PRIMARY KEY ("roomId", "userId"),
  CONSTRAINT "RoomBan_roomId_fkey"
    FOREIGN KEY ("roomId") REFERENCES "Room"("id")
    ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "RoomBan_userId_fkey"
    FOREIGN KEY ("userId") REFERENCES "PublicProfile"("id")
    ON DELETE CASCADE ON UPDATE CASCADE
);
CREATE INDEX "RoomBan_userId_createdAt_idx"
ON "RoomBan"("userId", "createdAt");

ALTER TABLE "RoomSeat" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "RoomSeat" FORCE ROW LEVEL SECURITY;
CREATE POLICY "RoomSeat_select_authenticated"
ON "RoomSeat"
FOR SELECT
USING (NULLIF(current_setting('app.current_user_id', true), '') IS NOT NULL);
CREATE POLICY "RoomSeat_insert_self"
ON "RoomSeat"
FOR INSERT
WITH CHECK (
  "userId" = NULLIF(current_setting('app.current_user_id', true), '')
  AND NOT EXISTS (
    SELECT 1
    FROM "RoomBan" AS ban
    WHERE ban."roomId" = "RoomSeat"."roomId"
      AND ban."userId" = "RoomSeat"."userId"
  )
);
CREATE POLICY "RoomSeat_update_self"
ON "RoomSeat"
FOR UPDATE
USING ("userId" = NULLIF(current_setting('app.current_user_id', true), ''))
WITH CHECK ("userId" = NULLIF(current_setting('app.current_user_id', true), ''));
CREATE POLICY "RoomSeat_delete_self_or_host"
ON "RoomSeat"
FOR DELETE
USING (
  "userId" = NULLIF(current_setting('app.current_user_id', true), '')
  OR EXISTS (
    SELECT 1
    FROM "Room" AS room
    WHERE room."id" = "RoomSeat"."roomId"
      AND room."hostId" = NULLIF(current_setting('app.current_user_id', true), '')
  )
);

ALTER TABLE "RoomBan" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "RoomBan" FORCE ROW LEVEL SECURITY;
CREATE POLICY "RoomBan_select_user_or_host"
ON "RoomBan"
FOR SELECT
USING (
  "userId" = NULLIF(current_setting('app.current_user_id', true), '')
  OR EXISTS (
    SELECT 1
    FROM "Room" AS room
    WHERE room."id" = "RoomBan"."roomId"
      AND room."hostId" = NULLIF(current_setting('app.current_user_id', true), '')
  )
);
CREATE POLICY "RoomBan_insert_room_host"
ON "RoomBan"
FOR INSERT
WITH CHECK (
  EXISTS (
    SELECT 1
    FROM "Room" AS room
    WHERE room."id" = "RoomBan"."roomId"
      AND room."hostId" = NULLIF(current_setting('app.current_user_id', true), '')
  )
);
CREATE POLICY "RoomBan_delete_room_host"
ON "RoomBan"
FOR DELETE
USING (
  EXISTS (
    SELECT 1
    FROM "Room" AS room
    WHERE room."id" = "RoomBan"."roomId"
      AND room."hostId" = NULLIF(current_setting('app.current_user_id', true), '')
  )
);
