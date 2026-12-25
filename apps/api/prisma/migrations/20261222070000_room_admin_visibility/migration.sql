CREATE POLICY "Room_select_admin"
ON "Room"
FOR SELECT
USING (current_setting('app.admin_access', true) = 'on');
