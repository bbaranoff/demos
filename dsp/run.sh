#!/usr/bin/env bash
# DSP demo: osmo-minioperator in DSP mode (TI mask ROM on c54x_exe), recorded with asciinema.
# Split screen in tmux: left, the README's commands (INSNS=120000 ./run-dsp.sh && ./verif.sh);
# right, tail -F of the DSP chain logs: dsp.log (c54x_exe), qemu.log (ARM, QEMU), osmocon.log.
# Long log lines are cut to the pane width on screen; the full logs are copied to logs/.
# No host PulseAudio: run-dsp.sh starts a local server in the container, verif.sh records
# gsm_audio.monitor (ROM vocoder output) into /tmp/verif/appelN.raw, copied to audio/.
#   ./run.sh            -> casts/dsp.cast, logs/*, audio/appel*.raw, logs/dsp-times.env
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
. "$HERE/../need.sh"; need_rec; need_image_omo
IMG="${IMG:-osmo-minioperator:latest}"
C=omo-dsp-rec; SOCK=omo-dsp-rec
COLS=180; ROWS=50
REPO=/opt/GSM/osmo-minioperator

docker rm -f "$C" >/dev/null 2>&1 || true
tmux -L "$SOCK" kill-server 2>/dev/null || true
docker image inspect "$IMG" --format "image: $IMG {{.Id}} created {{.Created}}" | tee "$HERE/logs/run.log"
docker run -d --name "$C" --init --cap-add NET_ADMIN --cap-add SYS_NICE --device /dev/net/tun \
  "$IMG" sleep infinity >/dev/null

# pane scripts (files, so no nested quoting)
cat > "$HERE/logs/.main.sh" <<M
#!/usr/bin/env bash
docker exec -it $C bash -c 'cd $REPO; echo "\$ INSNS=120000 ./run-dsp.sh && ./verif.sh"; INSNS=120000 ./run-dsp.sh && ./verif.sh; echo \$? > /tmp/verdict.rc'
sleep 8
tmux -L $SOCK kill-server
M
cat > "$HERE/logs/.tail.sh" <<'M'
#!/usr/bin/env bash
# $1 container, $2 log file name: wait for the file, then follow it, cut to the pane width
w=$(( $(tput cols) - 1 ))
exec docker exec -t "$1" bash -c "f=/tmp/c54x-pont/$2; until [ -e \$f ]; do sleep 0.3; done; tail -n +1 -F \$f 2>/dev/null | cut -c1-$w"
M
chmod +x "$HERE/logs/.main.sh" "$HERE/logs/.tail.sh"
L="$HERE/logs"
cat > "$HERE/logs/.tmux.sh" <<T
#!/usr/bin/env bash
t() { tmux -L $SOCK "\$@"; }
t -f /dev/null new-session -d -s rec -x $COLS -y $ROWS "$L/.main.sh"
t set -g status off
t set -g pane-border-status top
t set -g pane-border-format ' #{pane_title} '
t select-pane -t rec:0.0 -T 'osmo-minioperator: run-dsp.sh + verif.sh'
t split-window -h -t rec:0.0 "$L/.tail.sh $C dsp.log";     t select-pane -T 'tail -F dsp.log  (c54x_exe, TI ROM)'
t split-window -v -t rec:0.1 "$L/.tail.sh $C qemu.log";    t select-pane -T 'tail -F qemu.log  (ARM, QEMU)'
t split-window -v -t rec:0.2 "$L/.tail.sh $C osmocon.log"; t select-pane -T 'tail -F osmocon.log'
t set -g main-pane-width 88
t select-layout -t rec main-vertical
t select-pane -t rec:0.0
exec tmux -L $SOCK attach -t rec
T
chmod +x "$HERE/logs/.tmux.sh"

date +%s.%N > "$HERE/logs/.t_rec0"
TERM=xterm-256color COLUMNS=$COLS LINES=$ROWS asciinema rec -q --overwrite --cols $COLS --rows $ROWS \
  -t "osmo-minioperator, DSP mode: run-dsp.sh + verif.sh, with dsp/qemu/osmocon logs" \
  -c "$HERE/logs/.tmux.sh" "$HERE/casts/dsp.cast" </dev/null || true

RC=$(docker exec "$C" cat /tmp/verdict.rc 2>/dev/null || echo none)
echo "verif.sh exit status: $RC" | tee -a "$HERE/logs/run.log"
for f in dsp.log qemu.log osmocon.log mobile.log; do docker cp "$C:/tmp/c54x-pont/$f" "$HERE/logs/$f" 2>/dev/null || true; done
rm -f "$HERE"/audio/appel*.raw; docker cp "$C:/tmp/verif/." "$HERE/audio/" 2>/dev/null || true
docker rm -f "$C" >/dev/null
ls -la "$HERE/logs" "$HERE/audio" | tee -a "$HERE/logs/run.log"
