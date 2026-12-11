#!/usr/bin/env bash
# demo2 — scenario played INSIDE the container, under asciinema.
# qemu-calypso shunt demo (CALYPSO_SHUNT_LEGIT, bridge): camping + LU, SMS MO and MT,
# "call 1 600" ~10 s then "call 1 hangup", gr-gsm decoding of the recorded air.
# start-direct.sh is started without a terminal (setsid, empty stdin): otherwise it opens a
# whiptail "node identity" menu and waits for input (the bench started it with docker exec -d).
# Timestamps: /root/demo2-out/times.env (UTC epochs, to sync the audio with the cast).
set -uo pipefail
# fft-qc: the demo2 scenario (qemu-calypso, shunt) with the live I/Q capture of the bridge
# (iqcap.py on /tmp/iq_fft_ms.fifo and /tmp/iq_fft.fifo, PONT_AIRREC=1) for the spectrum / waterfall video.
# iqcap starts right after the stack: start-direct.sh cleans up stray processes when it starts.
# PONT_AIRREC_MAX_MB=8192: this pont feeds its FIFOs only while record.cfile is written, which stops at 512 MB (~59 s) by default.
mkdir -p /root/demo2-out
OUT=/root/demo2-out; mkdir -p "$OUT"
T="$OUT/times.env"; echo "T_CAST0=$(date +%s.%N)" > "$T"
G=$'\033[1;32m' C=$'\033[1;36m' Y=$'\033[1;33m' Z=$'\033[0m'
say() { printf '\n%s### %s%s\n' "$Y" "$*" "$Z"; }
run() { printf '\n%sroot@demo2-op1:%s#%s %s\n' "$G" "$(pwd | sed "s|^$HOME|~|")" "$Z" "$*"; eval "$@"; }
nocolor() { sed -u 's/\x1b\[[0-9;]*m//g'; }
vty() { printf 'enable\n%s\n' "$1" | socat -t3 - TCP:127.0.0.1:4247 | nocolor | tr -cd '\11\12\15\40-\176' | grep -a '#' ; }
mlog() { nocolor < /root/mobile.log | grep -a -E "$1" | tail -n "${2:-6}" | cut -c12-160; }
mm_idle() { nocolor < /root/mobile.log | grep -a "gsm48_mm.c:[0-9]* new state" | tail -1 | grep -q "MM IDLE, normal service"; }
wait_mm_idle() { timeout "$1" bash -c "$(declare -f nocolor mm_idle); until mm_idle; do sleep 1; done"; local r=$?; sleep 2; return $r; }
# Defect of the bench of the time (measured): now and then the first downlink frame of the
# dedicated channel is unreadable (MDL-ERROR cause 12, "frame unimplemented", state IDLE); the phone
# then stays stuck in dedicated mode, with no simulated radio link loss to get it out. Visible
# recovery: we restart the phone (shutdown / no shutdown), it redoes its Location Update.
ms_restart() {
    local n0; n0=$(grep -ac "LOCATION UPDATING ACCEPT" /root/mobile.log)
    printf 'enable\nconfigure terminal\nms 1\nshutdown\nend\n' | socat -t3 - TCP:127.0.0.1:4247 >/dev/null; sleep 3
    printf 'enable\nconfigure terminal\nms 1\nno shutdown\nend\n' | socat -t3 - TCP:127.0.0.1:4247 >/dev/null
    timeout 180 bash -c "until [ \$(grep -ac 'LOCATION UPDATING ACCEPT' /root/mobile.log) -gt $n0 ]; do sleep 1; done"
    mlog "IMSI DETACH INDICATION|LOCATION UPDATING ACCEPT" 2
}
ready() { wait_mm_idle 60 || { say "phone stuck in dedicated mode: restarting it"; run ms_restart; wait_mm_idle 60; }; }
CALL_SECS=${CALL_SECS:-27}   # on the line after answer: 5 s silence + demo-echotest message (22 s), up to its end
PAUSE=${PAUSE:-10}   # fixed wait between SMS, call and the rest (on top of the return to MM IDLE)
pause() { sleep "$PAUSE"; }
wait_for() { timeout "$1" bash -c "until grep -aqs -- '$2' $3; do sleep 1; done"; }

say "qemu-calypso, shunt mode (2026-08-28), replayed on a frozen Ubuntu 22.04"
run 'cat /etc/os-release | head -2'
run "dpkg-query -W gnuradio gr-osmosdr gr-gsm"
run 'qemu-system-arm --version | head -1; git -C /opt/GSM/qemu-src log -1 --format="qemu-src %h %ad" --date=short'
run 'cd /opt/GSM/osmo_egprs'
# The daemons it starts inherit start-direct.sh's output: we write it to a file,
# followed by tail --pid (which stops with start-direct.sh), not to a pipe they would keep open.
start_stack() {
    CALYPSO_NO_ATTACH=1 CALYPSO_BRIDGE=pont ENCRYPTION="a5 1" PONT_AIRREC=1 PONT_AIRREC_MAX_MB=8192 \
        setsid -w ./start-direct.sh </dev/null >/tmp/start-direct.log 2>&1 & local sd=$!
    tail -n +1 -f --pid="$sd" /tmp/start-direct.log | grep --line-buffered -E "^\[(FAIL| OK )\]" | grep --line-buffered -v -E "Validation des chemins|Arret de la pile"   # those two lines come from the frozen start-direct.sh (French), not shown
    wait "$sd"
}
run 'start_stack   # CALYPSO_NO_ATTACH=1 CALYPSO_BRIDGE=pont ENCRYPTION="a5 1" PONT_AIRREC=1 PONT_AIRREC_MAX_MB=8192 ./start-direct.sh'
nice -n 19 setsid python3 -I /root/iqcap.py /root/demo2-out > /root/demo2-out/iqcap.log 2>&1 < /dev/null &
IQPID=$!
run 'grep -a "calypso-manifest\] CALYPSO_SHUNT_LEGIT" /tmp/osmo-nitb/logs/qemu.log'

say "The phone camps and does its location update (osmocom-bb firmware in QEMU Calypso)"
wait_for 240 "LOCATION UPDATING ACCEPT" /root/mobile.log
# wait for the return to MM IDLE: an SMS sent before that is dropped by MM (MMSMS_REL_IND)
wait_mm_idle 60
run 'mlog "LOCATION UPDATING ACCEPT|TMSI REALLOCATION COMPLETE|-> MM IDLE, normal service" 3'

pause
say "SMS sent by the phone (MO) to 10001"
for essai in 1 2 3; do
    ready
    run 'vty "sms 1 10001 Hello from qemu-calypso, demo2"'
    wait_for 30 "RX SMS RP-ACK" /root/mobile.log && break
done
run 'mlog "TX: SMS|RX SMS RP-ACK" 3'

pause
say "SMS received by the phone (MT) from the SMSC"
# the first MT SMS sent too soon after the MO one was never paged (2026-11-08): give the network time
sleep "${MT_SLEEP:-15}"
for essai in 1 2 3; do
    ready
    run '/etc/osmocom/send-mt-sms.sh 001010001000001 "Hello from the network, demo2" >/dev/null'
    wait_for 45 "Hello from the network, demo2" /root/mobile.log && break
done
run 'mlog "RX SMS: |TX: SMS RP ACK" 2'

pause
say "Call to the 600 (Asterisk echo); sound recorded from gsm_audio, the phone's loudspeaker"
echo "T_AUDIO0=$(date +%s.%N)" >> "$T"
parec -d gsm_audio.monitor --format=s16le --rate=8000 --channels=1 --file-format=wav "$OUT/call.wav" & PAREC=$!
# the call goes out once MM is back to idle (otherwise: "Aborting connection with cause 16")
for essai in 1 2 3; do
    ready
    echo "T_CALL=$(date +%s.%N)" >> "$T"
    run 'vty "call 1 600"'
    wait_for 45 "mnccms.c:735 Call is answered" /root/mobile.log && break
    run 'vty "call 1 hangup"'
done
run 'mlog "received CONNECT|Call is answered" 2'
sleep "$CALL_SECS"
echo "T_HANGUP=$(date +%s.%N)" >> "$T"
run 'vty "call 1 hangup"'
sleep 2; kill "$PAREC" 2>/dev/null; wait "$PAREC" 2>/dev/null
echo "T_AUDIO1=$(date +%s.%N)" >> "$T"
run 'mlog "sending DISCONNECT|new state ACTIVE" 2'

kill "$IQPID" 2>/dev/null
say "End: camping, LU, SMS MO + MT, call to the 600 and hang-up, with the live I/Q"
