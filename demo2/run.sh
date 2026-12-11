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
IMG=${IMG:-calypso-demo2:rec}; NAME=${NAME:-demo2-run}
mkdir -p casts logs audio videos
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

echo "== asciinema recording inside the container"
docker exec "$NAME" mkdir -p /root/demo2-out
timeout 900 docker exec -e TERM=xterm-256color -e COLUMNS=80 -e LINES=24 "$NAME" \
  asciinema rec --overwrite -q -c /root/scenario.sh /root/demo2-out/demo2.cast
docker exec "$NAME" df -h /dev/shm /tmp / > logs/demo2-df.txt 2>&1 || true
docker exec "$NAME" bash -c "ls -laS /dev/shm | head -15" >> logs/demo2-df.txt 2>&1 || true
for f in demo2.cast call.wav times.env; do docker cp -q "$NAME:/root/demo2-out/$f" "logs/.$f"; done
mv logs/.demo2.cast casts/demo2.cast
docker exec "$NAME" bash -c 'cat /root/mobile.log' | sed 's/\x1b\[[0-9;]*m//g' > logs/demo2-mobile.log
docker exec "$NAME" bash -c 'cat /tmp/grgsm.out' > logs/demo2-grgsm.out 2>/dev/null || true
# Core network: the subscriber as seen by the MSC and the HLR, and what the MSC logged for its IMSI
docker exec "$NAME" bash -c 'IMSI=001010001000001
  vty() { printf "enable\n%s\n" "$2" | socat -t3 - TCP:127.0.0.1:$1 | tr -cd "\11\12\15\40-\176" | sed -n "/# $2/,\$p" | grep -v "^Osmo[A-Z]*#\s*\$"; }
  echo "== MSC (VTY 4254): show subscriber cache"; vty 4254 "show subscriber cache"
  echo; echo "== HLR (VTY 4258): show subscriber imsi $IMSI"; vty 4258 "show subscriber imsi $IMSI"
  echo; echo "== MSC: log lines mentioning IMSI-$IMSI or MSISDN 10001"
  { cat /var/log/osmocom/osmo-msc.log 2>/dev/null; journalctl -u osmo-msc --no-pager -q 2>/dev/null; } \
    | sed "s/\x1b\[[0-9;]*m//g" | grep -E "IMSI-?$IMSI|MSISDN-?10001|msisdn:10001" | head -80' > logs/demo2-core.txt 2>&1 || true
docker exec "$NAME" bash -c 'cat /dev/shm/pont.log' | sed 's/\x1b\[[0-9;]*m//g' > logs/demo2-pont.log 2>/dev/null || true
docker exec "$NAME" bash -c 'cat /tmp/start-direct.log' | sed 's/\x1b\[[0-9;]*m//g' > logs/demo2-start.log 2>/dev/null || true
# GPRS: processes, NS as seen by the SGSN (VTY 4245)
docker exec "$NAME" bash -c 'ps -o user,pid,etime,args -C osmo-ggsn,osmo-sgsn,osmo-pcu; echo; \
  printf "enable\nshow ns\n" | socat -t3 - TCP:127.0.0.1:4245 | tr -cd "\11\12\15\40-\176" | sed -n "/# show ns/,\$p"; \
  for u in osmo-ggsn osmo-sgsn osmo-pcu; do echo "== journal $u (bind/errors)"; journalctl -u $u --no-pager -q | grep -iE "bind|cannot|failed" | tail -3; done' > logs/demo2-gprs.txt 2>&1 || true

echo "== text log (cut at the last meaningful line)"
python3 -I -c 'import json,sys
for l in list(open(sys.argv[1]))[1:]:
    e=json.loads(l)
    if e[1]=="o": sys.stdout.write(e[2])' casts/demo2.cast | sed 's/\r$//; s/\x1b\[[0-9;?]*[a-zA-Z]//g' \
  | awk '{l[NR]=$0} /[^[:space:]]/{last=NR} END{for(i=1;i<=last;i++) print l[i]}' > logs/demo2.log

echo "== timestamped audio"
. logs/.times.env
UTC=$(date -u -d "@${T_AUDIO0%.*}" +%Y%m%dT%H%M%SZ)
WAV="audio/demo2-call-$UTC.wav"; mv logs/.call.wav "$WAV"
ffmpeg -hide_banner -loglevel error -y -i "$WAV" -metadata creation_time="$(date -u -d "@${T_AUDIO0%.*}" +%Y-%m-%dT%H:%M:%SZ)" \
  -metadata comment="call: call 1 600, source gsm_audio.monitor (osmo-gapk), start $T_AUDIO0" -c copy "$WAV.tmp.wav" && mv "$WAV.tmp.wav" "$WAV"
rel() { awk -v a="$1" -v b="$T_CAST0" 'BEGIN{printf "%.3f", a-b}'; }

echo "== trim to the voice (silencedetect -${SIL_DB:=40} dB, ${SIL_D:=0.5} s, margin ${MARGE:=0.2} s)"
VOICE="${WAV%.wav}.voix.wav"
ffmpeg -hide_banner -i "$WAV" -af "silencedetect=noise=-${SIL_DB}dB:d=${SIL_D}" -f null - 2>&1 \
  | grep -o "silence_\(start\|end\): [0-9.]*" > logs/demo2-silencedetect.txt
read -r V0 V1 DUR <<<"$(python3 -I - "$WAV" logs/demo2-silencedetect.txt "$MARGE" <<'PY'
import sys, wave
w = wave.open(sys.argv[1]); dur = w.getnframes() / w.getframerate(); m = float(sys.argv[3])
ev = [(l.split(":")[0], float(l.split(":")[1])) for l in open(sys.argv[2]) if l.strip()]
starts = [t for k, t in ev if k == "silence_start"]; ends = [t for k, t in ev if k == "silence_end"]
# voice start: end of the initial silence (if it starts at 0); voice end: start of the final silence
v0 = min((e for e in ends if starts and starts[0] <= 0.05 and e < dur - 0.05), default=0.0)
v1 = max((s for s in starts if s > v0), default=dur)
print(f"{max(0.0, v0 - m):.3f} {min(dur, v1 + m):.3f} {dur:.3f}")
PY
)"
ffmpeg -hide_banner -loglevel error -y -i "$WAV" -ss "$V0" -to "$V1" -c:a pcm_s16le "$VOICE"
DUR1=$(awk -v a="$V0" -v b="$V1" 'BEGIN{printf "%.3f", b-a}')
echo "  raw   : ${DUR} s   detections: $(tr '\n' ' ' < logs/demo2-silencedetect.txt)"
echo "  voice : ${V0} s -> ${V1} s of the raw track, i.e. ${DUR1} s ($(basename "$VOICE"))"
T_VOICE0=$(awk -v a="$T_AUDIO0" -v b="$V0" 'BEGIN{printf "%.6f", a+b}'); T_VOICE1=$(awk -v a="$T_AUDIO0" -v b="$V1" 'BEGIN{printf "%.6f", a+b}')
printf 'T_VOICE0=%s\nT_VOICE1=%s\n' "$T_VOICE0" "$T_VOICE1" >> logs/.times.env
AUDIO_AT=$(rel "$T_VOICE0")
cat > "${WAV%.wav}.json" <<J
{"file": "$(basename "$WAV")", "source": "gsm_audio.monitor (PulseAudio, osmo-gapk output of the phone)",
 "format": "s16le 8000 Hz mono", "start_utc_epoch": $T_AUDIO0, "end_utc_epoch": $T_AUDIO1,
 "call_utc_epoch": $T_CALL, "hangup_utc_epoch": $T_HANGUP,
 "cast_t0_utc_epoch": $T_CAST0,
 "voice": {"file": "$(basename "$VOICE")", "start_in_raw_s": $V0, "end_in_raw_s": $V1, "duration_s": $DUR1,
          "start_utc_epoch": $T_VOICE0, "end_utc_epoch": $T_VOICE1, "start_in_cast_s": $AUDIO_AT,
          "silencedetect": "-${SIL_DB} dB, ${SIL_D} s, margin ${MARGE} s"}}
J
mv logs/.times.env logs/demo2-times.env

echo "== MP4 (cast + sound)"
CALLOUTS=callouts.tsv KEEP="$(rel "$T_VOICE0"):$(rel "$T_VOICE1")" AUDIO="$VOICE" AUDIO_AT="$AUDIO_AT" \
  ../cast2mp4.sh casts/demo2.cast videos/demo2.mp4

{
  echo "date_utc:      $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "image:         $IMG $(docker image inspect -f '{{.Id}}' "$IMG")"
  echo "image_base:    $(docker image inspect -f '{{.Id}}' calypso-demo2:c3) (calypso-demo2:c3)"
  docker run --rm --entrypoint bash "$IMG" -c '
    echo "os:            $(. /etc/os-release; echo $PRETTY_NAME)"
    echo "packages:      $(dpkg-query -W -f="\${Package}=\${Version} " gnuradio gr-osmosdr gr-gsm asciinema)"
    echo "qemu-src:      $(git -C /opt/GSM/qemu-src rev-parse HEAD) (bbaranoff/qemu, tree = archived main, c3 state)"
    echo "osmo_egprs:    $(git -C /opt/GSM/osmo_egprs rev-parse HEAD)"
    echo "firmware:      $(git -C /opt/GSM/firmware rev-parse HEAD)"
    echo "osmocom-bb:    $(git -C /opt/GSM/osmocom-bb rev-parse HEAD)"'
  echo "cast sha256:   $(sha256sum casts/demo2.cast | cut -d' ' -f1)"
  echo "audio sha256:  $(sha256sum "$WAV" | cut -d' ' -f1)"
} > DEMO2_VERSIONS.txt

# Checks on the REAL logs (not on the cast, where the command line already contains the pattern)
rc=0
chk() { if grep -aqE "$2" "$1"; then echo "OK     $3"; else echo "MISSING $3"; rc=1; fi; }
chk logs/demo2-mobile.log 'gsm48_mm\.c:[0-9]+ LOCATION UPDATING ACCEPT'       "Location Update accepted"
chk logs/demo2-mobile.log 'gsm411_sms\.c:[0-9]+ RX SMS RP-ACK'                "SMS MO acknowledged (RP-ACK)"
chk logs/demo2-mobile.log 'RX SMS: .*UserData: "Hello from the network, demo2"' "SMS MT received"
chk logs/demo2-mobile.log 'mnccms\.c:[0-9]+ Call is answered'                 "call to 600 answered"
chk logs/demo2-mobile.log 'gsm48_cc\.c:[0-9]+ sending DISCONNECT'             "hang-up"
chk logs/demo2-grgsm.out  '^SCHBSIC 7 '                                        "gr-gsm: SCH decoded, BSIC 7"
chk logs/demo2-start.log  '^\[ OK \] Core — OsmoGGSN'                            "GGSN [OK]"
chk logs/demo2-start.log  '^\[ OK \] Core — OsmoSGSN'                            "SGSN [OK]"
chk logs/demo2-start.log  '^\[ OK \] Core — OsmoPCU'                             "PCU [OK]"
chk logs/demo2-gprs.txt   'NSVCI [0-9]+: UNBLOCKED'                              "NS PCU<->SGSN UP (show ns)"
if grep -q '^\[FAIL\]' logs/demo2-start.log; then echo "MISSING no [FAIL] at startup, found:"; grep '^\[FAIL\]' logs/demo2-start.log; rc=1; else echo "OK     no [FAIL] at startup"; fi
# the call audio must not be silent
if python3 -I -c 'import wave,array,math,sys
w=wave.open(sys.argv[1]); r=w.getframerate(); a=array.array("h",w.readframes(w.getnframes()))
m=max((math.sqrt(sum(x*x for x in a[i:i+r])/r) for i in range(0,max(len(a)-r,1),r)), default=0)
print("  audio: max RMS per second =", int(m)); sys.exit(0 if m > 200 else 1)' "$VOICE"; then echo "OK     voice present in the audio"; else echo "MISSING voice in the audio"; rc=1; fi
exit $rc
