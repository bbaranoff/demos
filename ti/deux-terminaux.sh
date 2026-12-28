# ti/deux-terminaux.sh: sourced after ti/scene-lib.sh by the scenes that show only two terminals
# (chaos, fake-cell): the ARM's console left, the mobile's log right, both live from the scene's own
# logs ($W/qosmocon.log, $W/mobile.log) with the bench's filters and colours. The commands run out
# of frame, in the window « main »; what the viewer reads is the tmux status bar (cap).
#   ecrans      opens the window « vue » (the two terminals) and shows it
#   cap TEXT    the caption, in the status bar
#   hlog F CMD  harvard.sh CMD, recorded to $W/F (script(1) keeps the colours; grep -a reads it)
#   lu F        $W/F without colours nor \r
ecrans() {
  win vue "tail -n +1 -F $W/qosmocon.log | grep -a --line-buffered -v -E 'L1CTL_(DATA|PARAM)_REQ|^updating measurement|^BAT-ADC|^[[:space:]]|TOA AVG|DPLL|CNTL_|=====|bat_|BCICTL|battery' | $COUL"
  tmux -L "$SOCK" split-window -h -d -t rec:vue -l 50% "tail -n +1 -F $W/mobile.log | grep -a --line-buffered -E 'LOCATION UPDATING|new state|CM SERVICE|SETUP|CALL PROCEEDING|ALERTING|CONNECT|DISCONNECT|RELEASE|Call |ASSIGNMENT|Changing CCCH|Mobile .1. initialized|SMS|REJ|unknown|NOTIFY|STATUS|HOLD|RETRIEVE|MON:' | $COUPE 95"
  tmux -L "$SOCK" set -g status on
  tmux -L "$SOCK" set -g status-interval 1
  tmux -L "$SOCK" set -g status-style 'bg=#0b2a0b,fg=#ffd75f,bold'
  tmux -L "$SOCK" set -g status-left-length 300
  tmux -L "$SOCK" set -g status-right ''
  tmux -L "$SOCK" set -g window-status-format ''
  tmux -L "$SOCK" set -g window-status-current-format ''
  vue vue
}
cap()  { tmux -L "$SOCK" set -g status-left " $* "; echo "$(date +%s.%N) cap $*" >> "$W/captions"; }
hlog() { local f=$1; shift; OSMO_ALL_LOGS=$W script -q -e -a -c "$HARVARD $*" "$W/$f" >/dev/null 2>&1 </dev/null || true; }
lu()   { sed 's/\x1b\[[0-9;]*m//g' "$W/$1" 2>/dev/null | tr -d '\r'; }
