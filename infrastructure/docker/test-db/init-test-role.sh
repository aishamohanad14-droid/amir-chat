#!/bin/sh
set -eu
umask 077

if [ "${TEST_DATABASE_NAME:-}" != "${POSTGRES_DB:-}" ] ||
  ! printf '%s' "${TEST_DATABASE_NAME:-}" | grep -Eq '^b0_[a-f0-9]{32}$' ||
  ! printf '%s' "${TEST_APP_PASSWORD:-}" | grep -Eq '^[A-Za-z0-9_-]{43}$'; then
  printf '%s\n' 'Test database bootstrap configuration is invalid.' >&2
  exit 1
fi

if ! bootstrap_identity="$(
  psql \
    --no-psqlrc \
    --tuples-only \
    --no-align \
    --set=ON_ERROR_STOP=1 \
    --set=test_database_name="$TEST_DATABASE_NAME" \
    --set=bootstrap_user="$POSTGRES_USER" \
    --username "$POSTGRES_USER" \
    --dbname "$POSTGRES_DB" \
    --command "SELECT CASE WHEN current_database() = :'test_database_name' AND current_user = :'bootstrap_user' AND (SELECT rolsuper FROM pg_roles WHERE rolname = current_user) THEN 'verified' ELSE 'mismatch' END" \
    2>/dev/null
)"; then
  printf '%s\n' 'Bootstrap database identity preflight failed.' >&2
  exit 1
fi

if [ "$bootstrap_identity" != 'verified' ]; then
  printf '%s\n' 'Bootstrap database identity did not match the disposable target.' >&2
  exit 1
fi

if ! psql \
  --no-psqlrc \
  --set=ON_ERROR_STOP=1 \
  --set=test_database_name="$TEST_DATABASE_NAME" \
  --set=test_app_password="$TEST_APP_PASSWORD" \
  --username "$POSTGRES_USER" \
  --dbname "$POSTGRES_DB" \
  >/dev/null 2>&1 <<'SQL'
REVOKE CONNECT ON DATABASE postgres FROM PUBLIC;
REVOKE CONNECT ON DATABASE template1 FROM PUBLIC;
REVOKE CONNECT ON DATABASE :"test_database_name" FROM PUBLIC;

CREATE ROLE b0_test_app
  LOGIN
  PASSWORD :'test_app_password'
  NOSUPERUSER
  NOCREATEDB
  NOCREATEROLE
  NOINHERIT
  NOREPLICATION
  NOBYPASSRLS;

GRANT CONNECT ON DATABASE :"test_database_name" TO b0_test_app;
GRANT USAGE, CREATE ON SCHEMA public TO b0_test_app;
SQL
then
  printf '%s\n' 'Restricted test database role initialization failed; details suppressed.' >&2
  exit 1
fi
