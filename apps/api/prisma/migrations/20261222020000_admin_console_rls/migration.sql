CREATE POLICY "User_select_admin"
ON "User"
FOR SELECT
USING (current_setting('app.admin_access', true) = 'on');
