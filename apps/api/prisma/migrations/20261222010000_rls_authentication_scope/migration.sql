DROP POLICY "User_select_scoped" ON "User";
CREATE POLICY "User_select_scoped"
ON "User"
FOR SELECT
USING (
  "id" = NULLIF(current_setting('app.current_user_id', true), '')
);

DROP POLICY "CoinTransaction_select_owner" ON "CoinTransaction";
CREATE POLICY "CoinTransaction_select_owner"
ON "CoinTransaction"
FOR SELECT
USING (
  "userId" = NULLIF(current_setting('app.current_user_id', true), '')
);

DROP POLICY "CoinTransaction_insert_owner" ON "CoinTransaction";
CREATE POLICY "CoinTransaction_insert_owner"
ON "CoinTransaction"
FOR INSERT
WITH CHECK (
  "userId" = NULLIF(current_setting('app.current_user_id', true), '')
);
