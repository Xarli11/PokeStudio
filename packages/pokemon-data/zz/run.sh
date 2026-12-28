#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."; NEW=$PWD; OLD=$RUNNER_TEMP/old/packages/pokemon-data
q(){ psql "$INGEST_LOCK_TEST_DB_URL" -v ON_ERROR_STOP=1 -qAt "$@"; }
load(){ (cd "$1" && node_modules/.bin/tsx zz/load.mts "$RUNNER_TEMP/data/$2"); }
digest(){ q -c 'select * from chk.digest order by t'; }
integrity(){ echo "integridad: $(q -f ../../scripts/ci/integrity.sql)"; curl -sf "$SUPABASE_URL/rest/v1/machine?select=item_slug&limit=1" -H "apikey: $SUPABASE_PUBLISHABLE_KEY" -H "Authorization: Bearer $SUPABASE_PUBLISHABLE_KEY"; echo; }
rerun(){ a=$(q -c 'select md5 from chk.rowids'); echo "== repetir carga"; load "$NEW" today; b=$(q -c 'select md5 from chk.rowids'); test "$a" = "$b"; echo "repetición: mismas filas, id y fechas"; }
q -f zz/check.sql
if [ "$1" = red ]; then
  node_modules/.bin/vitest run tests/persist.integration.test.ts
  cp "$OLD/src/persist.ts" "$OLD/src/normalize.ts" src/
  if NO_COLOR=1 node_modules/.bin/vitest run tests/persist.integration.test.ts > /tmp/red 2>&1; then echo "NO FALLAN"; exit 1; fi
  grep -E "^ +(×|FAIL)|Error:|Tests " /tmp/red | sort -u | head -30; exit 0
fi
case "$1" in
fresh) load "$NEW" today; integrity; rerun;;
broken) load "$OLD" sept; integrity
  echo "== código anterior con datos de hoy (debe fallar)"; if load "$OLD" today | tee /tmp/o; then echo "NO FALLÓ"; exit 1; fi; grep -q machine_move_version_group_key /tmp/o; digest
  echo "== código nuevo sobre la base rota"; load "$NEW" today; integrity; rerun;;
kill) load "$OLD" sept; q -c 'create table chk.sept as select * from chk.facts'
  for n in $KILLS; do echo "== corte $n"; set +e; KILL_AT=$n load "$NEW" today; rc=$?; set -e; echo "salida $rc"; test $rc -eq 137; integrity
    q -c "create table chk.i$n as select * from chk.facts"; done
  echo "== recuperación"; load "$NEW" today; integrity; q -c 'create table chk.today as select * from chk.facts'
  for n in $KILLS; do r=$(q -c "select (select count(*) from (select * from chk.sept intersect select * from chk.today except select * from chk.i$n) a)||' perdidos, '||(select count(*) from (select * from chk.i$n except (select * from chk.sept union select * from chk.today)) b)||' ajenos, '||(select count(*)-count(distinct (t,v)) from chk.i$n)||' duplicados'"); echo "corte $n: $r"; test "$r" = "0 perdidos, 0 ajenos, 0 duplicados"; done
  rerun;;
esac
digest | tee "$RUNNER_TEMP/digest.txt"
