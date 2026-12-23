#!/bin/bash
# Sentinel Forge H3 (lab): seal every finished UTC day of the 5651 archive.
# raw/DAY.log -> SHA-256 -> signed/DAY.manifest (chained to the previous one) -> RFC 3161 token DAY.tsr
# Only a hash leaves the host, never a log line. Safe to run again: finished days are skipped.
set -uo pipefail
umask 027
BASE=${SF5651_BASE:-/var/log/sf5651}
TSA_URL=${SF5651_TSA_URL:-https://freetsa.org/tsr}
TSA_DIR=${SF5651_TSA_DIR:-/etc/sf5651/tsa}
RAW=$BASE/raw; SIGNED=$BASE/signed
TODAY=$(date -u +%F)

say() { echo "$* base=$BASE"; logger -t sf5651 -- "$* base=$BASE" 2>/dev/null || true; }
hash_of() { sha256sum "$1" | cut -d' ' -f1; }
lock_file() { chattr +i "$@" 2>/dev/null || say "status=warn reason=chattr_failed file=$1"; }

exec 9>"$BASE/.lock" || exit 1
flock -n 9 || { say "status=error reason=already_running"; exit 1; }

failed=0; sealed=0
shopt -s nullglob
for raw in "$RAW"/????-??-??.log; do
  day=$(basename "$raw" .log)
  [[ $day < $TODAY ]] || continue
  man=$SIGNED/$day.manifest; tsr=$SIGNED/$day.tsr
  [[ -s $tsr ]] && continue

  if [[ ! -s $man ]]; then
    prev_day=none; prev_hash=none; gap=0
    last=$(find "$SIGNED" -maxdepth 1 -name '????-??-??.manifest' | sort | tail -1)
    if [[ -n $last ]]; then
      prev_day=$(basename "$last" .manifest)
      if [[ $day < $prev_day ]]; then
        say "status=error day=$day reason=older_than_last_sealed_day"; failed=1; continue
      fi
      prev_hash=$(hash_of "$last")
      gap=$(( ( $(date -ud "$day" +%s) - $(date -ud "$prev_day" +%s) ) / 86400 - 1 ))
    fi
    lock_file "$raw"
    {
      echo "day=$day"
      echo "file=raw/$day.log"
      echo "bytes=$(stat -c %s "$raw")"
      echo "lines=$(wc -l < "$raw")"
      echo "sha256=$(hash_of "$raw")"
      echo "prev_day=$prev_day"
      echo "prev_manifest_sha256=$prev_hash"
      echo "days_without_records_before=$gap"
      echo "sealed_at=$(date -u +%FT%TZ)"
    } > "$man.tmp" && mv "$man.tmp" "$man" && lock_file "$man"
  fi

  tmp=$(mktemp -d)
  if openssl ts -query -data "$man" -sha256 -cert -out "$tmp/q.tsq" 2>/dev/null \
     && curl -fsS -m 30 -H 'Content-Type: application/timestamp-query' \
          --data-binary "@$tmp/q.tsq" -o "$tmp/r.tsr" "$TSA_URL" \
     && openssl ts -verify -queryfile "$tmp/q.tsq" -in "$tmp/r.tsr" \
          -CAfile "$TSA_DIR/cacert.pem" -untrusted "$TSA_DIR/tsa.crt" >/dev/null 2>&1
  then
    install -m 0640 "$tmp/r.tsr" "$tsr" && lock_file "$tsr"
    sealed=$((sealed+1)); say "status=sealed day=$day sha256=$(sed -n 's/^sha256=//p' "$man")"
  else
    failed=1; say "status=error day=$day reason=timestamp_failed"
  fi
  rm -rf "$tmp"
done
say "status=run_finished sealed=$sealed failed=$failed"
exit $failed
