#!/bin/sh
# Download Spawning Tool replays into a folder, 25 per list page, politely paced.
# get.sh <out dir> <query> [pages]
#   pros:            get.sh ../replays/pro "pro_only=on&patch=180"
#   Diamond-tagged:  get.sh ../replays/ladder "tag=285&patch=180"   (Platinum: tag=277)
# Patch ids: 180 = 5.0.17, 170 = 5.0.16. "race" in the form is a honeypot, not a filter.
out=$1; q=$2; pages=${3:-40}; mkdir -p "$out"
for p in $(seq 1 "$pages"); do
  page=$(curl -sfL -A "Mozilla/5.0" "https://lotv.spawningtool.com/replays/?coop=n&order_by=play&$q&p=$p") || break
  ids=$(printf '%s' "$page" | grep -o '/[0-9]*/download/' | sort -u | tr -dc '0-9\n')
  [ -z "$ids" ] && break
  for id in $ids; do
    [ -f "$out/$id.SC2Replay" ] || { curl -sfL -A "Mozilla/5.0" "https://lotv.spawningtool.com/$id/download/" -o "$out/$id.SC2Replay"; sleep 0.3; }
  done
  echo "page $p: $(ls "$out" | wc -l)"
done
