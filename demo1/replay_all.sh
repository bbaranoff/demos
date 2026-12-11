#!/usr/bin/env bash
# Replays both recordings from scratch. Requirements: Docker.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd); cd "$HERE"
./boot/replay.sh
./install/replay.sh

# MP4 videos, waiting moments sped up (needs agg and ffmpeg on the host)
OUT=${OUT:-$HERE}
mkdir -p "$OUT/videos"   # cast2mp4.sh installs agg and ffmpeg if missing (need.sh)
CMD_HOLD=3 ../cast2mp4.sh "$OUT/casts/boot.cast" "$OUT/videos/boot.mp4"   # boot: each command 3 s on screen
../cast2mp4.sh "$OUT/casts/install.cast" "$OUT/videos/install.mp4"
