#!/bin/bash
while true; do
  if ! pgrep -f "next dev" > /dev/null; then
    echo "$(date): Starting dev server..." >> /home/z/my-project/watchdog.log
    cd /home/z/my-project && bun run dev >> /home/z/my-project/dev.log 2>&1 &
    sleep 8
  fi
  sleep 3
done
