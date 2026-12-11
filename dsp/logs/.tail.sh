#!/usr/bin/env bash
# $1 container, $2 log file name: wait for the file, then follow it, cut to the pane width
w=$(( $(tput cols) - 1 ))
exec docker exec -t "$1" bash -c "f=/tmp/c54x-pont/$2; until [ -e \$f ]; do sleep 0.3; done; tail -n +1 -F \$f 2>/dev/null | cut -c1-$w"
