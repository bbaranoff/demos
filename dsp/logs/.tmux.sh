#!/usr/bin/env bash
t() { tmux -L omo-dsp-rec "$@"; }
t -f /dev/null new-session -d -s rec -x 180 -y 50 "/home/nirvana/talk/demos/dsp/logs/.main.sh"
t set -g status off
t set -g pane-border-status top
t set -g pane-border-format ' #{pane_title} '
t select-pane -t rec:0.0 -T 'osmo-minioperator: run-dsp.sh + verif.sh'
t split-window -h -t rec:0.0 "/home/nirvana/talk/demos/dsp/logs/.tail.sh omo-dsp-rec dsp.log";     t select-pane -T 'tail -F dsp.log  (c54x_exe, TI ROM)'
t split-window -v -t rec:0.1 "/home/nirvana/talk/demos/dsp/logs/.tail.sh omo-dsp-rec qemu.log";    t select-pane -T 'tail -F qemu.log  (ARM, QEMU)'
t split-window -v -t rec:0.2 "/home/nirvana/talk/demos/dsp/logs/.tail.sh omo-dsp-rec osmocon.log"; t select-pane -T 'tail -F osmocon.log'
t set -g main-pane-width 88
t select-layout -t rec main-vertical
t select-pane -t rec:0.0
exec tmux -L omo-dsp-rec attach -t rec
