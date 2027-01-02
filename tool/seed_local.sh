#!/usr/bin/env bash
# Fills the LOCAL Supabase with people, tasks, goals and friends
# (supabase/seed/local_people.sql), uploads their photos and writes
# build/local.json, to run the app against it:
#
#   supabase start
#   tool/seed_local.sh
#   flutter run --dart-define-from-file=build/local.json
set -euo pipefail
cd "$(dirname "$0")/.."

status=$(supabase status -o env 2>/dev/null) || {
  echo "The local Supabase is not running: supabase start" >&2
  exit 1
}
value() { sed -n "s/^$1=\"\{0,1\}\([^\"]*\)\"\{0,1\}$/\1/p" <<<"$status" | head -1; }
api=$(value API_URL)
public_key=$(value PUBLISHABLE_KEY)
[ -n "$public_key" ] || public_key=$(value ANON_KEY)
secret_key=$(value SECRET_KEY)
[ -n "$secret_key" ] || secret_key=$(value SERVICE_ROLE_KEY)
case "$api" in
  http://127.0.0.1:* | http://localhost:*) ;;
  *) echo "Not a local Supabase: $api" >&2; exit 1 ;;
esac

# The days of the tasks are those of this machine.
zone=$(readlink /etc/localtime | sed 's#.*/zoneinfo/##' || true)
project=$(sed -n 's/^project_id = "\(.*\)"/\1/p' supabase/config.toml)
docker exec -i -e PGTZ="${zone:-UTC}" "supabase_db_$project" \
  psql -q -v ON_ERROR_STOP=1 -U postgres -d postgres < supabase/seed/local_people.sql

ana=00000000-0000-4000-a000-000000000002
upload() { # <photo> <task>
  for suffix in "" _thumb; do
    curl -fsS -o /dev/null -X POST \
      "$api/storage/v1/object/task-photos/$ana/$2/$2$suffix.jpg" \
      -H "apikey: $secret_key" -H "Authorization: Bearer $secret_key" \
      -H "Content-Type: image/jpeg" -H "x-upsert: true" \
      --data-binary "@supabase/seed/photos/$1.jpg"
  done
}
upload plant 00000000-0000-4000-9000-000000000011
upload desk 00000000-0000-4000-9000-000000000013

mkdir -p build
printf '{"SUPABASE_URL":"%s","SUPABASE_ANON_KEY":"%s"}\n' "$api" "$public_key" > build/local.json
echo "Done. Sign in as vale@kairo.test (password in supabase/seed/local_people.sql)."
