#!/usr/bin/env bash
# Uploads the files of the demo packs (content_library_files.tsv) to the
# bucket `library` of a Supabase project. Run it after the migration, which
# makes the bucket, and content_library.sql, which names the files.
#
#   SUPABASE_URL=https://<ref>.supabase.co SUPABASE_SECRET_KEY=<key> \
#     seeds/upload_content_library.sh
#
# SUPABASE_SECRET_KEY is the project's secret key (or the legacy service_role
# key): it passes row level security, so keep it out of the app and of git.
# ASSETS is where the paths of the list start, the example app by default. A
# file already there is replaced: the script may be run again.
set -euo pipefail

: "${SUPABASE_URL:?the address of the project}"
: "${SUPABASE_SECRET_KEY:?the secret key of the project}"

HERE="$(cd "$(dirname "$0")" && pwd)"
ASSETS="${ASSETS:-$HERE/../..}"

uploaded=0
while IFS=$'\t' read -r asset path type; do
  # The key goes through a pipe, never into the arguments other users see.
  curl --silent --show-error --fail-with-body --retry 3 --output /dev/null \
    --request POST "${SUPABASE_URL%/}/storage/v1/object/library/$path" \
    --header @<(printf 'apikey: %s\nAuthorization: Bearer %s\n' \
      "$SUPABASE_SECRET_KEY" "$SUPABASE_SECRET_KEY") \
    --header "Content-Type: $type" \
    --header "x-upsert: true" \
    --data-binary "@$ASSETS/$asset" || {
    echo "not uploaded: $path" >&2
    exit 1
  }
  uploaded=$((uploaded + 1))
done <"$HERE/content_library_files.tsv"
echo "uploaded $uploaded files"
