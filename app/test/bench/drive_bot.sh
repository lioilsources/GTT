#!/usr/bin/env bash
# Drives every city with the bot of drive_bot.dart in three processes; results in run/drivebot/.
#   app/test/bench/drive_bot.sh [city …]        BOT_WILD_MINUTES=120 = random-player game time per city
set -uo pipefail
cd "$(dirname "$0")/../.."
out=../run/drivebot; mkdir -p "$out"
cities=("$@"); [ ${#cities[@]} -eq 0 ] && cities=($(ls ../build/packs))
n=${BOT_JOBS:-3}; tag=${BOT_TAG:-job}
for ((k = 0; k < n; k++)); do
  part=(); for ((i = k; i < ${#cities[@]}; i += n)); do part+=("${cities[i]}"); done
  [ ${#part[@]} -eq 0 ] && continue
  # Two flutter builds at once break each other: start the next job when this one drives, and try
  # again when the build lost the race.
  for try in 1 2 3 4; do
    BOT_CITY=$(IFS=,; echo "${part[*]}") BOT_MODE=${BOT_MODE:-cover,wild} flutter test --no-pub test/bench/drive_bot.dart > "$out/$tag$k.log" 2>&1 &
    pid=$!
    until grep -aq "drive bot" "$out/$tag$k.log" || ! kill -0 "$pid" 2>/dev/null; do sleep 2; done
    kill -0 "$pid" 2>/dev/null && break
  done
done
wait
grep -ah BOT_DONE "$out/$tag"*.log
echo ALL_DONE
