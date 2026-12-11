#!/usr/bin/env bash
# make-all-blank.sh [STEP...]: make-all.sh inside a blank ubuntu:24.04 container. Nothing from the host but
# Docker: every tool (agg, ffmpeg, asciinema, tmux, quarto, playwright + chromium) is installed in the container
# by need.sh, and the demo images are built with no cache (step "images"). The container drives the host's
# Docker through its socket; the talk repo is mounted at the same path, because the recorders bind-mount
# folders of it into their own containers. Default steps: those of make-all.sh with no argument.
#   sudo ./make-all-blank.sh            sudo ./make-all-blank.sh mp4 slides video
# Logs: LOGDIR (default <talk>/demos/worklog), one file per run, plus each demo's logs.
set -euo pipefail
D=$(cd "$(dirname "$0")" && pwd); T=$(cd "$D/.." && pwd)
LOGDIR=${LOGDIR:-$D/worklog}; mkdir -p "$LOGDIR"
docker pull -q ubuntu:24.04
EXTRA=(); [ "$LOGDIR" != "$D/worklog" ] && EXTRA=(-v "$LOGDIR:$LOGDIR")
exec docker run --rm -v /var/run/docker.sock:/var/run/docker.sock -v "$T:$T" "${EXTRA[@]}" -w "$D" \
  -e LOGDIR="$LOGDIR" -e OWNER="$(stat -c %u:%g "$T")" -e DEBIAN_FRONTEND=noninteractive \
  ubuntu:24.04 bash -c 'apt-get update -qq && apt-get install -y -qq --no-install-recommends ca-certificates >/dev/null && exec ./make-all.sh "$@"' make-all "$@"
