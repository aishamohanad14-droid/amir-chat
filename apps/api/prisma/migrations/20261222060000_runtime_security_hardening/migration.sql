ALTER ROLE amir_runtime
  NOSUPERUSER
  NOCREATEDB
  NOCREATEROLE
  NOINHERIT
  NOBYPASSRLS;

ALTER TABLE "Room" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "Room" FORCE ROW LEVEL SECURITY;

CREATE POLICY "Room_update_admin"
ON "Room"
FOR UPDATE
USING (current_setting('app.admin_access', true) = 'on')
WITH CHECK (current_setting('app.admin_access', true) = 'on');

GRANT UPDATE ("isBanned", "updatedAt")
ON TABLE "User"
TO amir_runtime;

GRANT UPDATE ("isLive", "updatedAt")
ON TABLE "Room"
TO amir_runtime;
