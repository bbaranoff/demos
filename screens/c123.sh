#!/usr/bin/env bash
# screens/c123.sh layer1|rssi|magnetite: a screenshot of the emulated phone in its skin, on the bench
# as it is now (TI mode: osmo-all pbx; the DSP is c54x_exe on TI's ROM, dspcon), into
# screens/<what>.png (its logs in screens/logs/<what>-*.log), with screens/<what>.txt: source · command · date (the deck prints it under it).
#   layer1     OsmocomBB layer1 (the bench's firmware) + the mobile, camped        C123 skin
#   rssi       OsmocomBB rssi firmware (github.com/bbaranoff/firmware): BSIC, RxLev, LAI, cell id   C123 skin
#   magnetite  FreeCalypso Magnetite (TI's TCS211 stack), c139-flash.img of the same repository   C139 skin
# The phone of osmo-all is stopped for the shot and started again after it. The window is
# osmo-gtk's c123 (osmo-c123-gtk.py: the skin photo, the LCD QEMU publishes in /dev/shm/calypso_lcd),
# on a virtual screen (Xvfb :78); the shot is that window, without its status line.
#   FIRMWARE=~/firmware (clone of github.com/bbaranoff/firmware)  OSMO_GTK=~/osmo-gtk  WAIT=seconds
set -euo pipefail
QUOI=${1:?layer1|rssi|magnetite}
HERE="$(cd "$(dirname "$0")" && pwd)"
FWREPO=${FIRMWARE:-/home/nirvana/firmware}; GTK=${OSMO_GTK:-/home/nirvana/osmo-gtk}
ROMD=${DSPCON_ROM:-/root/.cache/dspcon/rom}; DPY=:78
W=$(mktemp -d -p /var/tmp "c123-$QUOI.XXXXXX")
case $QUOI in
  layer1)    FW=/opt/GSM/firmware/board/compal_e88/layer1.highram.bin; MODELE=c123; WAIT=${WAIT:-0} ;;
  rssi)      FW=$FWREPO/board/compal_e88/rssi.highram.bin; MODELE=c123; WAIT=${WAIT:-20}; KEYS=${KEYS:-ok}; WAIT2=${WAIT2:-40} ;;
  magnetite) FW=$FWREPO/magnetite/c139-flash.img; MODELE=c139; WAIT=${WAIT:-90} ;;
  *) echo "screens/c123.sh: layer1, rssi or magnetite" >&2; exit 2 ;;
esac
[ -f "$FW" ] || { echo "screens/c123.sh: no $FW (git clone https://github.com/bbaranoff/firmware $FWREPO)" >&2; exit 1; }
pgrep -f 'pont/pont_dsp.py' >/dev/null || { echo "screens/c123.sh: the bench is not in TI mode: osmo-all pbx" >&2; exit 1; }

declare -A AVANT=()
if tmux has-session -t osmo-all 2>/dev/null; then
  while IFS=$'\t' read -r n c; do case $n in dspcon|qosmocon|mobile) AVANT[$n]=$c ;; esac
  done < <(tmux list-windows -t osmo-all -F $'#{window_name}\t#{pane_start_command}')
fi
arret_tel() { for n in c123 mobile qosmocon qemu-system-arm dspcon c54x_exe; do pkill -x "$n" 2>/dev/null || true; done
              for i in $(seq 25); do pgrep -x 'mobile|qosmocon|qemu-system-arm|dspcon|c54x_exe' >/dev/null || break; sleep 0.2; done
              rm -f /tmp/osmocom_l2; }
PIDS=()
fin() {
  for p in "${PIDS[@]}"; do kill "$p" 2>/dev/null || true; done
  arret_tel
  for n in dspcon qosmocon mobile; do [ -n "${AVANT[$n]:-}" ] && tmux respawn-window -k -t "osmo-all:$n" "${AVANT[$n]}"; done
  rm -rf "$W"
}
trap fin EXIT
arret_tel
attendre() { timeout "$1" bash -c "until $2; do sleep 0.5; done"; }
ecoute() { ss -lxH 2>/dev/null | grep -qw -- "$1"; }; export -f ecoute

rm -f /tmp/calypso_dsp.sock
dspcon -r "$ROMD" > "$W/dspcon.log" 2>&1 & PIDS+=($!)
attendre 30 "ecoute /tmp/calypso_dsp.sock"
if [ "$QUOI" = magnetite ]; then
  CMD="CALYPSO_DSP_EXTERN=/tmp/calypso_dsp.sock CALYPSO_LCD=c139 qemu-system-arm -M calypso -cpu ti925t -drive if=pflash,file=c139-flash.img,format=raw"
  cp "$FW" "$W/flash.img"
  CALYPSO_DSP_EXTERN=/tmp/calypso_dsp.sock CALYPSO_LCD=c139 CALYPSO_LCD_SHM=/dev/shm/calypso_lcd CALYPSO_KEYS_SOCK=/tmp/calypso_keys.sock \
    /opt/GSM/qemu-install/bin/qemu-system-arm -M calypso -cpu ti925t -display none -parallel none -serial pty -serial pty \
    -drive if=pflash,file="$W/flash.img",format=raw > "$W/qemu.log" 2>&1 & PIDS+=($!)
else
  CMD="qosmocon -m romload -i 100 $(basename "$FW")"
  stdbuf -oL -eL qosmocon -m romload -i 100 "$FW" > "$W/qosmocon.log" 2>&1 & PIDS+=($!)
  attendre 60 "grep -aq 'running now' $W/qosmocon.log"
  if [ "$QUOI" = layer1 ]; then
    attendre 30 "ecoute /tmp/osmocom_l2"; sleep 1
    stdbuf -oL -eL mobile -c /root/.osmocom/bb/mobile.cfg > "$W/mobile.log" 2>&1 & PIDS+=($!)
    CMD="$CMD; mobile -c ~/.osmocom/bb/mobile.cfg"
    attendre 120 "grep -aq 'LOCATION UPDATING ACCEPT' $W/mobile.log" || true
  fi
fi
sleep "$WAIT"
# keys pressed on the phone before the shot (QEMU's keypad socket): rssi, OK = sync on the cell: BSIC, LAI, cell id
for k in ${KEYS:-}; do python3 -I -c 'import socket,sys; s=socket.socket(socket.AF_UNIX,socket.SOCK_DGRAM); s.sendto(("tap %s 200" % sys.argv[1]).encode(),"/tmp/calypso_keys.sock")' "$k"; sleep 1; done
[ -n "${KEYS:-}" ] && sleep "${WAIT2:-30}"

Xvfb "$DPY" -screen 0 1280x1024x24 -nolisten tcp >/dev/null 2>&1 & PIDS+=($!)
export DISPLAY=$DPY; attendre 10 "xdotool getdisplaygeometry >/dev/null 2>&1"
/usr/bin/python3 "$GTK/tools/osmo-c123-gtk.py" --modele "$MODELE" --lcd /dev/shm/calypso_lcd --keys /tmp/calypso_keys.sock \
  > "$W/c123.log" 2>&1 & GP=$!; PIDS+=($GP)
id=""; for _ in $(seq 50); do id=$(xdotool search --onlyvisible --pid "$GP" 2>/dev/null | head -1 || true); [ -n "$id" ] && break; sleep 0.2; done
[ -n "$id" ] || { echo "screens/c123.sh: no c123 window" >&2; cat "$W/c123.log" >&2; exit 1; }
xdotool windowmove "$id" 0 0; sleep 3
eval "$(xdotool getwindowgeometry --shell "$id")"
H=$(( HEIGHT - ${STATUS_PX:-26} ))                     # without the status line under the photo
ffmpeg -v error -y -f x11grab -video_size "${WIDTH}x${H}" -i "$DPY+0,0" -frames:v 1 "$HERE/$QUOI.png"
case $QUOI in
  layer1)    SRC="OsmocomBB layer1, /opt/GSM/firmware (qosmo $(dpkg-query -W -f '${Version}' qosmo 2>/dev/null)), TI ROM 3606 on c54x-exe $(dpkg-query -W -f '${Version}' c54x-exe 2>/dev/null)" ;;
  rssi)      SRC="OsmocomBB rssi, github.com/bbaranoff/firmware $(git -C "$FWREPO" rev-parse --short HEAD), TI ROM 3606 on c54x-exe" ;;
  magnetite) SRC="FreeCalypso Magnetite c139 (hybrid-ui-vo), github.com/bbaranoff/firmware $(git -C "$FWREPO" rev-parse --short HEAD)" ;;
esac
printf '%s · %s%s; osmo-gtk c123 --modele %s, screens/c123.sh %s · %s\n' "$SRC" "$CMD" "${KEYS:+; key $KEYS}" "$MODELE" "$QUOI" "$(date +%F)" > "$HERE/$QUOI.txt"
mkdir -p "$HERE/logs"; for f in "$W"/*.log; do cp "$f" "$HERE/logs/$QUOI-$(basename "$f")"; done
echo "screens/$QUOI.png ($WIDTH x $H): $(cat "$HERE/$QUOI.txt")"
