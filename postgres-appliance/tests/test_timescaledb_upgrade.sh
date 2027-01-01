#!/bin/bash
set -euo pipefail

# Optional offline test: pass PG17 images with different TimescaleDB defaults.
# Example: bash test_timescaledb_upgrade.sh spilo:17.6 spilo:17.11
old=${1:?expected source image}
new=${2:?expected target image}
scripts=$(cd "$(dirname "$0")/../scripts" && pwd)
run=(docker run --rm -i --pull=never --network none --user postgres --entrypoint bash
     -e PATH=/usr/lib/postgresql/17/bin:/usr/bin:/bin -e PGHOST=/tmp -e PGDATA=/tmp/pg)

create_fixture() {
    "${run[@]}" "$old" -se <<'OLD'
initdb -A trust --encoding=UTF8 --locale=C >/dev/null
cat >> "$PGDATA/postgresql.conf" <<'CONF'
listen_addresses = ''
unix_socket_directories = '/tmp'
shared_preload_libraries = 'pg_stat_statements,pg_auth_mon,set_user,timescaledb,pg_cron,pg_stat_kcache,pg_duckdb'
log_statement = 'ddl'
CONF
pg_ctl -l /tmp/server.log -w start >/dev/null
psql -Xq -v ON_ERROR_STOP=1 <<'SQL'
CREATE EXTENSION timescaledb;
CREATE EXTENSION pg_duckdb;
CREATE DATABASE app;
\c app
CREATE EXTENSION timescaledb;
CREATE EXTENSION pg_duckdb;
SQL
pg_ctl -m fast -w stop >/dev/null
tar -C /tmp -cf - pg
OLD
}

create_fixture | "${run[@]}" \
    -v "$scripts/post_init.sh:/scripts/post_init.sh:ro" \
    -v "$scripts/on_role_change.sh:/scripts/on_role_change.sh:ro" "$new" -ec "$(cat <<'NEW'
tar -C /tmp -xf -
mkdir /tmp/pg_log
touch /tmp/pg_log/postgresql-{0..7}.csv
pg_ctl -l /tmp/server.log -w start
mkdir /tmp/hooks
export POST_INIT_EXEC_DIR=/tmp/hooks
cat > /tmp/hooks/check <<'HOOK'
#!/bin/bash
psql -XAtc 'SHOW timescaledb.disable_load' > /tmp/hook-setting
HOOK
chmod +x /tmp/hooks/check
timeout 30 /scripts/on_role_change.sh human true on_role_change primary test >/dev/null
test "$(cat /tmp/hook-setting)" = off
for db in postgres app; do
    test "$(psql -XAt -d "$db" -c "SELECT count(*) FROM pg_available_extensions
        WHERE name IN ('timescaledb','pg_duckdb') AND installed_version = default_version")" = 2
done
test "$(psql -XAt -d template1 -c "SELECT count(*) FROM pg_extension WHERE extname = 'timescaledb'")" = 0
/scripts/post_init.sh human postgres >/dev/null
# Both databases must upgrade exactly once, including across a repeat invocation.
test "$(grep -c 'statement: ALTER EXTENSION timescaledb UPDATE' /tmp/server.log)" = 2
pg_ctl -m fast -w stop
NEW
)"
