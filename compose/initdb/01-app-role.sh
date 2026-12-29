#!/bin/sh
# Cria o papel da aplicação (sem DDL, sem bypass de RLS).
# Roda só na primeira inicialização do volume do PostgreSQL.
set -e

: "${DB_APP_USER:?DB_APP_USER não definido}"
: "${DB_APP_PASSWORD:?DB_APP_PASSWORD não definido}"

# Os valores entram como variáveis do psql. :"app_user" vira identificador
# e :'app_pass' vira literal, ambos com aspas escapadas pelo próprio psql.
# O heredoc é literal ('SQL'), então o shell não interpola nada no SQL.
psql -v ON_ERROR_STOP=1 \
  -v app_user="$DB_APP_USER" \
  -v app_pass="$DB_APP_PASSWORD" \
  -U "$POSTGRES_USER" -d "$POSTGRES_DB" <<'SQL'
CREATE ROLE :"app_user" LOGIN PASSWORD :'app_pass'
  NOSUPERUSER NOCREATEDB NOCREATEROLE NOBYPASSRLS;
SQL
