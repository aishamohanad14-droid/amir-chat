ALTER TABLE "User"
ADD COLUMN "googleSubject" TEXT;

CREATE UNIQUE INDEX "User_googleSubject_key"
ON "User"("googleSubject");

DROP POLICY "User_select_scoped" ON "User";
CREATE POLICY "User_select_scoped"
ON "User"
FOR SELECT
USING (
  "id" = NULLIF(current_setting('app.current_user_id', true), '')
  OR (
    current_setting('app.auth_action', true) = 'google'
    AND "googleSubject" =
      NULLIF(current_setting('app.google_subject', true), '')
  )
);

DROP POLICY "User_insert_registration" ON "User";
CREATE POLICY "User_insert_registration"
ON "User"
FOR INSERT
WITH CHECK (
  current_setting('app.auth_action', true) IN ('register', 'google')
  AND "role" = 'USER'
);
