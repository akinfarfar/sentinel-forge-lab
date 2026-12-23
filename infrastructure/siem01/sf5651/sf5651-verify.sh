#!/bin/bash
# Sentinel Forge H3 (lab): check the 5651 archive. Read-only. Exit 0 = every sealed day is intact.
set -uo pipefail
BASE=${SF5651_BASE:-/var/log/sf5651}
TSA_DIR=${SF5651_TSA_DIR:-/etc/sf5651/tsa}
RAW=$BASE/raw; SIGNED=$BASE/signed
TODAY=$(date -u +%F)
bad=0; n=0; prev_day=none; prev_hash=none
hash_of() { sha256sum "$1" | cut -d' ' -f1; }
field() { sed -n "s/^$1=//p" "$2"; }
shopt -s nullglob
for man in "$SIGNED"/????-??-??.manifest; do
  day=$(basename "$man" .manifest); raw=$RAW/$day.log; tsr=$SIGNED/$day.tsr; err=()
  if [[ ! -r $raw ]]; then err+=("raw file missing")
  elif [[ $(hash_of "$raw") != "$(field sha256 "$man")" ]]; then err+=("log content changed"); fi
  [[ $(field prev_day "$man") == "$prev_day" && $(field prev_manifest_sha256 "$man") == "$prev_hash" ]] \
    || err+=("chain broken: does not follow $prev_day")
  stamp=-
  if [[ ! -s $tsr ]]; then err+=("no timestamp")
  elif openssl ts -verify -data "$man" -in "$tsr" -CAfile "$TSA_DIR/cacert.pem" \
         -untrusted "$TSA_DIR/tsa.crt" >/dev/null 2>&1; then
    stamp=$(openssl ts -reply -in "$tsr" -text 2>/dev/null | sed -n 's/^Time stamp: //p')
  else err+=("timestamp does not match manifest"); fi
  if ((${#err[@]})); then
    bad=$((bad+1)); printf 'BAD  %s  %s\n' "$day" "$(IFS=';'; echo "${err[*]}")"
  else
    printf 'OK   %s  lines=%s  stamped=%s\n' "$day" "$(field lines "$man")" "$stamp"
  fi
  prev_day=$day; prev_hash=$(hash_of "$man"); n=$((n+1))
done
for raw in "$RAW"/????-??-??.log; do
  day=$(basename "$raw" .log)
  [[ $day < $TODAY && ! -e $SIGNED/$day.manifest ]] && { bad=$((bad+1)); echo "BAD  $day  not sealed"; }
done
echo "status=verify_finished checked=$n bad=$bad last_sealed=$prev_day base=$BASE"
((bad == 0))
