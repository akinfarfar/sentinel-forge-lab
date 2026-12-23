#!/bin/bash
# Sentinel Forge H3 (lab): copy every sealed day to a bucket with a retention rule.
# Uses a write-only pre-authenticated URL, so this host can add objects but not read, list or delete them.
set -uo pipefail
umask 027
BASE=${SF5651_BASE:-/var/log/sf5651}
URL_FILE=${SF5651_URL_FILE:-/etc/sf5651/bucket.url}
PREFIX=${SF5651_PREFIX:-archive}
DONE=$BASE/offsite

say() { echo "$* base=$BASE"; logger -t sf5651 -- "$* base=$BASE" 2>/dev/null || true; }

[[ -r $URL_FILE ]] || { say "status=error reason=bucket_url_missing"; exit 1; }
url=$(tr -d '[:space:]' < "$URL_FILE"); url=${url%/}
mkdir -p "$DONE"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT

put() { # $1 = local file, $2 = object name
  local md5 code
  md5=$(openssl md5 -binary "$1" | base64)
  # The URL is a secret: pass it on stdin, not on the command line where ps would show it
  code=$(printf 'url = "%s/%s/%s"\n' "$url" "$PREFIX" "$2" | curl -sS -m 300 -K - -T "$1" \
           -H "Content-MD5: $md5" -H 'If-None-Match: *' -o /dev/null -w '%{http_code}')
  case $code in
    200) return 0 ;;
    412) say "status=warn object=$2 reason=already_in_bucket"; return 0 ;;
    *)   say "status=error object=$2 reason=upload_failed http=$code"; return 1 ;;
  esac
}

failed=0; copied=0
shopt -s nullglob
for tsr in "$BASE"/signed/????-??-??.tsr; do
  day=$(basename "$tsr" .tsr)
  [[ -e $DONE/$day.ok ]] && continue
  gzip -nc "$BASE/raw/$day.log" > "$tmp/$day.log.gz" || { failed=1; continue; }
  ok=1
  for f in "$tmp/$day.log.gz" "$BASE/signed/$day.manifest" "$tsr"; do
    name=$(basename "$f")
    [[ -e $DONE/$name.sent ]] && continue
    if put "$f" "$name"; then touch "$DONE/$name.sent"; else ok=0; fi
  done
  if ((ok)); then
    touch "$DONE/$day.ok"; rm -f "$DONE/$day".*.sent
    copied=$((copied+1)); say "status=copied day=$day"
  else
    failed=1
  fi
  rm -f "$tmp/$day.log.gz"
done
last=$(find "$DONE" -name '????-??-??.ok' -printf '%f\n' | sort | tail -1); last=${last:-none.ok}
say "status=copy_finished copied=$copied copy_failed=$failed last_copied=${last%.ok}"
exit $failed
