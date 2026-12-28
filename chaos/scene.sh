#!/usr/bin/env bash
# chaos: the free ROM under fire. Free mode (the DSP: c54x_exe on the free ROM, dspcon). The phone
# boots and camps; harvard.sh verifies the ROM, then runs its script « chaos »: during a call to 600,
# code grafted on the free ROM hands the ARM thirty absurd blocks at random, their fields filled with
# the signature 40c3deadbeef: fake SMS, fake calls, USSD, hold and retrieve rejects, unknown messages,
# nonsense on the SACCH, DSP errors... The mobile's own log lines, in osmocom's colours. At the end
# harvard.sh puts the ROM back and verifies it word for word, and the mobile is still on the cell.
# Played by ti/run.sh chaos (DSPCON_ROM = the free ROM). Slide « Demo: chaos, on the free ROM ».
. "$BASE/ti/scene-lib.sh"
cd "$W"
asterisk -rx "core show version" >/dev/null 2>&1 || { echo "chaos: Asterisk does not answer: osmo-all --rom-free pbx" >&2; exit 1; }
[ -s "$ROMD/calypso_dsp.PROM0.bin" ] || { echo "chaos: no free ROM in $ROMD" >&2; exit 1; }
# harvard.sh colours only a tty: script(1) keeps the tty, shows the output and writes the log (grep -a reads it)
hlog() { local f=$1; shift; printf '%sroot@%s:~#%s harvard.sh %s\n' "$G" "$H" "$Z" "$*"; OSMO_ALL_LOGS=$W script -q -e -a -c "$HARVARD $*" "$W/$f"; }   # harvard reads the mobile in $OSMO_ALL_LOGS/mobile.log: ours, not osmo-all's

phase 1.5
say "Free mode: the network and the bridge are up; the phone is off"
run "pgrep -a -f 'pont/pont_dsp.py' | cut -c1-70; systemctl is-active osmo-bts-trx osmo-msc"
say "The phone: the DSP (c54x_exe, the free ROM), then QEMU, then the mobile"
telephone
vue dspcon; phase 3
camp 120; phase 1; sleep 3

vue main; phase 1
clear
say "The free ROM in the DSP, before: word for word against its images"
hlog harvard-before.log verify
sleep 3
clear
say "Chaos: a call to 600, and thirty absurd orders from the DSP, at random, signed 40c3deadbeef"
say "What you see is the mobile's own log: it rejects, drops, or says unknown. Right: the DSP, live"
moniteur
hlog harvard.log run_script chaos
sleep 2
tmux -L "$SOCK" kill-pane -t rec:main.1 2>/dev/null || true
say "After: the ROM, word for word, and the mobile back in idle"
camp 60
run "sed 's/\x1b\[[0-9;]*m//g' harvard.log | grep -a -E 'identical|lines written|MM connection|cell selection'"
run "vty 'show ms' | tee after.txt | grep -E 'cell selection|mobility|call control'"
sleep 4
phase end
