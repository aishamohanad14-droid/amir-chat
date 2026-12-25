CREATE POLICY "Room_select_authenticated"
ON "Room"
FOR SELECT
USING (
  NULLIF(current_setting('app.current_user_id', true), '') IS NOT NULL
  AND "isLive" = true
);

CREATE POLICY "Room_insert_host"
ON "Room"
FOR INSERT
WITH CHECK (
  "hostId" = NULLIF(current_setting('app.current_user_id', true), '')
);
