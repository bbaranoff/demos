#!/usr/bin/env bash
# Video of the full demo2 install: Docker build without cache (gr-gsm -c3, bench of the time, QEMU)
# then the demo up to the call to 600 with the voice.
# Outputs: casts/demo2-install.cast, logs/demo2-install.log, videos/demo2-install.mp4
# Host requirements: Docker, git, python3, asciinema, agg, ffmpeg. Duration: about one hour.
set -euo pipefail
export LC_ALL=C.UTF-8
HERE=$(cd "$(dirname "$0")" && pwd); cd "$HERE"
ASC=${ASCIINEMA:-$(command -v asciinema || echo /root/.env/bin/asciinema)}
mkdir -p casts logs videos
"$ASC" rec --overwrite -q --cols 140 --rows 40 -c "$HERE/install_steps.sh" casts/demo2-install.cast
python3 -I -c 'import json,sys
for l in list(open(sys.argv[1]))[1:]:
    e=json.loads(l)
    if e[1]=="o": sys.stdout.write(e[2])' casts/demo2-install.cast | sed 's/\r$//; s/\x1b\[[0-9;?]*[a-zA-Z]//g' \
  | awk '{l[NR]=$0} /[^[:space:]]/{last=NR} END{for(i=1;i<=last;i++) print l[i]}' > logs/demo2-install.log
. logs/demo2-install-times.env; . logs/demo2-times.env
VOICE=$(ls -t audio/demo2-call-*.voix.wav | head -1)   # track trimmed by run.sh (silencedetect)
rel() { awk -v a="$1" -v b="$T_OUT0" 'BEGIN{printf "%.3f", a-b}'; }
TARGET=${TARGET:-15} KEEP="$(rel "$T_VOICE0"):$(rel "$T_VOICE1")" AUDIO="$VOICE" AUDIO_AT="$(rel "$T_VOICE0")" \
  ../cast2mp4.sh casts/demo2-install.cast videos/demo2-install.mp4
