#!/usr/bin/env bash
# fake-cell: the DSP lies to the ARM about the cell. Free mode (the DSP: c54x_exe on the free ROM).
# The phone camps on the real cell, 001-01-1-6001. harvard.sh cgi forces another identity,
# 001-02-3-4, in the system information the DSP hands to the ARM: the firmware believes it, updates
# its location, and its own VTY says it is registered on 001-02-3-4. The network still sees the phone
# on the real cell: nothing went over the air. Then the setting is put back and the mobile returns.
# Second half: keep, and the lie holds until cgi off. Played by ti/run.sh fake-cell (DSPCON_ROM = the
# free ROM). Slide « Demo: the DSP lies about the cell ».
. "$BASE/ti/scene-lib.sh"
cd "$W"
[ -s "$ROMD/calypso_dsp.PROM0.bin" ] || { echo "fake-cell: no free ROM in $ROMD" >&2; exit 1; }
hlog() { local f=$1; shift; printf '%sroot@%s:~#%s harvard.sh %s\n' "$G" "$H" "$Z" "$*"; OSMO_ALL_LOGS=$W script -q -e -a -c "$HARVARD $*" "$W/$f"; }   # harvard reads the mobile in $OSMO_ALL_LOGS/mobile.log: ours, not osmo-all's

phase 1.5
say "Free mode: the network and the bridge are up; the phone is off"
run "pgrep -a -f 'pont/pont_dsp.py' | cut -c1-70; systemctl is-active osmo-bts-trx osmo-msc"
say "The phone: the DSP (c54x_exe, the free ROM), then QEMU, then the mobile"
telephone
vue qosmocon; phase 3
camp 120; phase 1; sleep 3

vue main; phase 1
clear
say "The cell: as the mobile sees it, as the network has it, and what the DSP forces (nothing yet)"
hlog harvard.log cgi
sleep 4
say "The DSP rewrites the cell identity in the system information it hands to the ARM: 001-02-3-4"
say "The firmware believes it and updates its location. Nothing went over the air"
hlog harvard.log cgi 1 2 3 4
sleep 2
vue mobile; sleep 6
vue main
say "The mobile's log: the location updates, and its monitor line while the lie held"
run "grep -a 'LOCATION UPDATING' mobile.log | tail -4 | cut -c1-120"
run "grep -a -c 'CGI=001-02-3-4' mobile.log"
sleep 3
say "keep: the lie holds until cgi off"
hlog harvard.log cgi 1 2 3 4 keep
sleep 12
run "vty 'show ms' | grep -E 'cell selection|ARFCN'"
hlog harvard.log cgi off
sleep 8
run "vty 'show ms' | tee after.txt | grep -E 'cell selection|ARFCN|mobility'"
sleep 3
phase end
