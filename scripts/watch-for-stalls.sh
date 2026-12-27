#!/bin/bash
# Records what the simulated app is doing when a test run goes quiet, to tell a frozen app from a slow machine.
# Usage: watch-for-stalls.sh <test log> <output folder>. Runs until it is stopped.
log="$1"; out="$2"; count=0
mkdir -p "$out"
while sleep 20; do
  [ -f "$log" ] || continue
  quiet=$(( $(date +%s) - $(stat -f %m "$log") ))
  [ "$quiet" -ge 90 ] && [ "$count" -lt 6 ] || continue
  pid="$(pgrep -f 'ClusterNav\.app/ClusterNav( |$)' | head -1)"
  [ -n "$pid" ] || continue
  count=$((count + 1))
  {
    date; echo "The log has been quiet for $quiet s"; uptime; sysctl vm.swapusage hw.ncpu
    tail -2 "$log" | cut -c1-200
    ps -o pid,stat,%cpu,time,etime,rss -p "$pid"
    echo "Busiest:"; ps -Aro pid,%cpu,stat,comm | head -12
  } > "$out/stall-$count.txt" 2>&1
  sample "$pid" 5 -mayDie -file "$out/stall-$count-app.txt" > /dev/null 2>&1
done
