#!/usr/bin/env bash
# demo2 — replays the qemu-calypso shunt demo in an isolated container and produces:
#   casts/demo2.cast   asciinema recording (made INSIDE the container)
#   logs/demo2.log     raw text output, cut at the last meaningful line
#   audio/demo2-call-<UTC>.wav + .json   decoded call sound (gsm_audio, no microphone), timestamped
#   videos/demo2.mp4   cast + sound, long stretches sped up (banner), call in real time
#   DEMO2_VERSIONS.txt hash, versions, image
# Host requirements: Docker (images built by build/build.sh), python3, agg, ffmpeg.
# The container: default bridge network, no published port, no host mount, private cgroup.
set -euo pipefail
export LC_ALL=C.UTF-8   # decimal point (printf/awk), whatever the host locale
HERE=$(cd "$(dirname "$0")" && pwd); cd "$HERE"
. "$HERE/../need.sh"; need_rec; need_py; need_apt ffmpeg; [ "${IMG:-calypso-demo2:rec}" = calypso-demo2:rec ] && need_image_demo2
IMG=${IMG:-calypso-demo2:rec}; NAME=${NAME:-fftqc-run}
mkdir -p casts logs audio videos iq
docker rm -f "$NAME" >/dev/null 2>&1 || true
trap 'docker rm -f "$NAME" >/dev/null 2>&1 || true' EXIT

echo "== container $NAME ($IMG)"
docker run -dit --name "$NAME" --hostname demo2-op1 \
  --privileged --cgroupns private --ulimit rtprio=18 --shm-size=8g \
  --tmpfs /tmp:exec,rw,mode=1777,size=2g --tmpfs /run:exec,size=64m --tmpfs /run/lock \
  -e OPERATOR_ID=1 -e OSMO_ROLE=operator -e N_MS=2 "$IMG" bash >/dev/null
for i in $(seq 1 60); do [ "$(docker exec "$NAME" systemctl is-system-running 2>/dev/null)" = running ] && break; sleep 1; done

echo "== operator address on a dummy interface of the container (GGSN: gtp bind-ip, SGSN: NS)"
# At the time, start.sh plugged the container into a docker network 192.168.<op+1>.0/24 at .10;
# the templates (osmo-ggsn.cfg, osmo-sgsn.cfg, osmo-bsc.cfg nsvc) write that address via
# op_private_ip. We compute it with the SAME function and set it in the container's netns:
# nothing on the host side (whose current bench already holds 192.168.2.1 and .10).
docker exec "$NAME" bash -c 'eval "$(grep -E "^op_private_ip\(\)" /opt/GSM/osmo_egprs/lib/gabarits.sh)"
  ip=$(op_private_ip "$OPERATOR_ID") && ip link add gsm-op type dummy && ip addr add "$ip/24" dev gsm-op \
  && ip link set gsm-op up && ip -br addr show gsm-op' | tee logs/demo2-gsm-op.txt

echo "== preparation (what start.sh did on the host: globals.conf + templates)"
docker exec "$NAME" bash -lc 'cd /opt/GSM/osmo_egprs && ./generate_configs.sh >/dev/null \
  && CALYPSO_NO_ATTACH=1 timeout 600 ./start-direct.sh --regen' > logs/demo2-prep.log 2>&1 || true
grep -q "MCC=001" <(docker exec "$NAME" cat /opt/GSM/osmo_egprs/globals.conf) || { echo "preparation failed (logs/demo2-prep.log)"; exit 1; }

echo "== asciinema recording inside the container (demo2 scenario + I/Q capture)"
docker cp -q scenario.sh "$NAME:/root/scenario-fft.sh"
docker cp -q ../osmo/iqcap.py "$NAME:/root/iqcap.py"
docker exec "$NAME" mkdir -p /root/demo2-out
timeout 1200 docker exec -e TERM=xterm-256color -e COLUMNS=80 -e LINES=24 "$NAME" \
  asciinema rec --overwrite -q -c "bash /root/scenario-fft.sh" /root/demo2-out/fft.cast
docker cp -q "$NAME:/root/demo2-out/fft.cast" casts/fft-qc.cast
docker cp -q "$NAME:/root/demo2-out/call.wav" audio/call.wav
docker cp -q "$NAME:/root/demo2-out/times.env" logs/scenario-times.env
for f in iq_ul.t iq_ul.f16 iq_dl.t iq_dl.f16 iqcap.log; do docker cp -q "$NAME:/root/demo2-out/$f" "iq/$f"; done
docker exec "$NAME" bash -c 'cat /root/mobile.log' | sed 's/\x1b\[[0-9;]*m//g' > logs/mobile.log

echo "== demos/osmo/mp4.sh format: audio/call.raw, logs/times.env (T_REC0 = start of the cast, T_CALL0 = start of the audio)"
. logs/scenario-times.env
ffmpeg -hide_banner -loglevel error -y -i audio/call.wav -f s16le -ar 8000 -ac 1 audio/call.raw
printf 'T_REC0=%s\nT_CALL0=%s\nRC=0\n' "$T_CAST0" "$T_AUDIO0" > logs/times.env
cat logs/times.env

echo "== MP4: terminal + spectrum / waterfalls, call sound"
../osmo/mp4.sh fft-qc   # labels of the I/Q panel: mp4.conf
owner "$HERE"
