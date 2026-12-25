ALTER TABLE "User"
ADD COLUMN "isBanned" BOOLEAN NOT NULL DEFAULT false;

CREATE POLICY "User_update_admin"
ON "User"
FOR UPDATE
USING (current_setting('app.admin_access', true) = 'on')
WITH CHECK (current_setting('app.admin_access', true) = 'on');

CREATE POLICY "RoomSeat_delete_admin"
ON "RoomSeat"
FOR DELETE
USING (current_setting('app.admin_access', true) = 'on');

CREATE POLICY "RoomSeat_select_admin"
ON "RoomSeat"
FOR SELECT
USING (current_setting('app.admin_access', true) = 'on');
