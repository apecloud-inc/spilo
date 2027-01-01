#!/bin/bash

readonly HUMAN_ROLE=$1
shift

"$@"


readonly dbname=postgres
if [[ "${*: -3:1}" == "on_role_change" && "${*: -2:1}" == "primary" ]]; then
    # The old TimescaleDB library may be missing until post_init upgrades each database.
    num=30  # wait 30 seconds for end of recovery
    while  [[ $((num--)) -gt 0 ]]; do
        if [[ "$(PGOPTIONS="$PGOPTIONS -c timescaledb.disable_load=on" psql -X -d "$dbname" -tAc 'SELECT pg_catalog.pg_is_in_recovery()')" == "f" ]]; then
            /scripts/post_init.sh "$HUMAN_ROLE" "$dbname" || exit $?
            # Extension upgrades can drop tables selected by a concurrent ANALYZE.
            vacuumdb -aZ > /dev/null 2>&1 &
            exit 0
        else
            sleep 1
        fi
    done
fi
