# demos: the recordings of the talk « Emulating the baseband »

Everything the talk shows that was recorded: the scripts that record it, the casts, logs and sound
of each take, and the videos. The talk ([bbaranoff/talk](https://github.com/bbaranoff/talk)) takes this
repository as a submodule, in `quarto/demos/`, and plays the videos from there; this is the only place the
videos are.

Each folder is one demo: its recorder (`run.sh`, `scene.sh`), `logs/` (the take's logs, `run.log`: date,
host, package versions, commits), `casts/` or the raw screencast (`videos/raw.mkv`, not committed),
`audio/`, and `videos/<name>.mp4`. The deck prints under each video the line *file · origin · date*
taken from these logs.

## Watch, or run again

The videos are in `<demo>/videos/`. To run a demo again, use the talk's own command, which works in a copy and
checks the result in the logs:

```bash
git clone --recurse-submodules https://github.com/bbaranoff/talk && cd talk
sudo ./talk.sh install           # Ubuntu 24.04: the bench, from ppa:pl4ystore/ppa
sudo ./talk.sh demo dsp-onoff    # ./talk.sh list: the names
```

The recorders below (`run.sh`) write into this repository: they are for making new takes.

## The demos

| Folder | What it shows | Slide | How it is recorded |
|---|---|---|---|
| `demo1/` | virt_calypso: `boot.sh`, the QEMU Calypso machine (`calypso-high`) boots an OsmocomBB hello world (`boot.mp4`, 2026-12-10, on the bench host); full install in a blank Ubuntu 24.04 (`install.mp4`) | ch. 1, *Demo: boot* | `demo1/replay_all.sh`, `demo1/boot/record-host.sh` |
| `grgsm-iq/` | gr-gsm mode, live, on the bench installed from the PPA (`osmo-all --no-rom pbx`): `qosmocon -D none`, the bridge `pont.py`, boot, location update, call to 600 with its voice; `grgsm_livemon` and `grgsm_capture` on the radio of the interface, `grgsm_decode` (SCH BSIC 7, BCCH), spectrum of both directions | ch. 2, *Demo: the shunt, and its I/Q* | `grgsm-iq/run.sh` (Xvfb + xterm + tmux, ffmpeg x11grab with the `gsm_audio` sound) |
| `arm/` | TI mode (`osmo-all pbx`: dspcon = c54x_exe on TI's ROM, qosmocon = QEMU with its gdb stub, mobile): the phone camps, then `harvard.sh gdb fn` and `harvard.sh gdb demo hello` write « hello a 40c3 » into the ARM's RAM and call the firmware's own `puts()`; the firmware's console prints it in colour | ch. 3, *Demo: the ARM, under gdb* | `ti/run.sh arm` (`arm/scene.sh`) |
| `dsp-onoff/` | TI mode, during a call to 600: `harvard.sh dsp` (the live DSP), `stop` (pause at a frame boundary: registers, ROM at PC; the whole chain waits), `go`; the voice stops and comes back (`logs/son.raw`: the take's sound, real time) | ch. 3, *Demo: the DSP, on, off, on*, *The pause, in the logs* | `ti/run.sh dsp-onoff` (`dsp-onoff/scene.sh`) |
| `magnetite/` | TI mode, TI's own firmware (FreeCalypso Magnetite) as a second phone: it registers, calls 600, hangs up, receives a text message and opens it; the phone, the network's log and QEMU's log in one window, in A5/0 (`logs/`: `msc.log`, `sms.log`, `a5.log`, `pont.log` of a new take) | ch. 4, *TI's own firmware* | `magnetite-film` (package `osmo-all`); `talk.sh demo magnetite` |
| `dsp-dump/` | TI mode, no network: OsmocomBB's `compal_dsp_dump` on qosmocon + dspcon; the DSP reads its own ROM, the console prints it, `diff` with the Pirelli DP-L10 dump: 6917 lines of 6917 (`logs/qosmocon.log`) | ch. 4, *Demo: the DSP dumps its own ROM*, *The dump, diffed* | `SANS_RESEAU=1 ti/run.sh dsp-dump` (`dsp-dump/scene.sh`) |
| `screens/` | the emulated phone in its skin (osmo-gtk `c123`, the LCD QEMU publishes): `rssi.png`, the OsmocomBB rssi firmware synced on the cell (BSIC, LAI, cell id); `magnetite.png`, FreeCalypso Magnetite (TI's firmware, C139) registered on the network, one more phone beside the bench's (`logs/magnetite-reseau.log`: the IMMEDIATE ASSIGNMENT, the MSC's subscriber); `<name>.txt` = source · command · date | *Original firmware*, *TI's own firmware* | `screens/c123.sh rssi`, `screens/c123.sh magnetite` (also `layer1`) |
| `dsp/` | osmo-minioperator in DSP mode (2026-11-08): `run-dsp.sh` + `verif.sh`, two calls to 600 with the decoded sound, verdict OK (`verdict.mp4`) | ch. 4, *The verdict* (logs) | `dsp/run.sh` |
| `toa23/` | c54x_exe `tools/toa23/reproduce.sh` cold on a blank Ubuntu 24.04: the « magic 23 », 5-line summary, exit 0 | ch. 5, *Demo: the proof, cold* | `toa23/run.sh` |
| `uplink/` | « hello 40c3 » said into the microphone, coded by the TI ROM vocoder, sent up to Asterisk and echoed; the sound is the GSM uplink alone | *Bonus: the uplink* | `osmo/uplink-live.sh`, `osmo/uplink-mp4.sh` |
| `demo2/` | qemu-calypso, shunt mode, as of 2026-08-28, replayed on a frozen Ubuntu 22.04: LU, SMS MO+MT, call to 600, gr-gsm decoding (`demo2.mp4`, `demo2-install.mp4`) | backup, not in the deck | `demo2/build/build.sh && demo2/run.sh`; `snapshots/MANIFEST.md` |
| `fft-qc/`, `fft/` | the I/Q live: spectrum, waterfalls, power per timeslot, beside the call (qemu-calypso shunt; osmo-minioperator) | backup | `fft-qc/run.sh`, `osmo/fft.sh` |
| `chaos/` | free mode (`osmo-all --rom-free pbx`): the phone camps on the free ROM; `harvard.sh verify`, then `run_script chaos`: during a call to 600, code grafted on the free ROM hands the ARM thirty absurd blocks signed 40c3deadbeef (fake SMS, calls, USSD, rejects, unknown messages, SACCH nonsense, DSP errors); the ROM put back and verified identical, the mobile back in idle (`logs/harvard.log`, `after.txt`) | ch. 6, *Demo: chaos, on the free ROM* | `DSPCON_ROM=<free ROM> ti/run.sh chaos` (`chaos/scene.sh`); `talk.sh demo chaos` |
| `fake-cell/` | free mode: `harvard.sh cgi 1 2 3 4` makes the DSP rewrite the cell identity in the system information it hands to the ARM; the firmware updates its location and its VTY says 001-02-3-4 while the network still has the phone on 001-01-1-6001; `keep`, then `cgi off` and the mobile comes back (`logs/harvard.log`, `mobile.log`, `after.txt`) | ch. 6, *Demo: the DSP lies about the cell* | `DSPCON_ROM=<free ROM> ti/run.sh fake-cell` (`fake-cell/scene.sh`); `talk.sh demo fake-cell` |
| `free-call/` | free mode: the whole phone on the free ROM; location update, two calls to 600, voice both ways, back on the cell (`logs/verdict.log`, `audio/`); no video | ch. 6 | `talk.sh demo free-call` |
| `rom-libre/` | free mode, cold (public clones, binutils tic54x, `construire.sh`, `dsp_tester`, vocoder against libgsm): 35 tests of 36 pass (`logs/tester.log`) | ch. 6 | `rom-libre/run.sh` |
| `deck/` | the whole deck as a video, each step 5 s, the demos in full with their sound | rehearsal | `make-all.sh video` (`quarto/tools/deck-video.py`) |

## Tools

- `ti/run.sh NAME [--mp4-only]`: the recorder of the TI-mode demos (`ti/scene-lib.sh`: the phone in tmux
  windows coloured like the bench, `harvard.sh`, vty, waits). It stops osmo-all's phone for the take and
  starts it again after.
- `commun/`: `montage.py` (raw screencast + `logs/phases` → MP4, long stretches sped up, the sound kept
  at speed 1), `coupe.py` (cut lines to the screen width, ANSI colours kept), `vty.py`.
- `make-all.sh`: everything again (`sudo ./make-all.sh`, or steps: `rec-arm`, `rec-dsp-onoff`,
  `rec-grgsm-iq`, `rec-screens`, `mp4`, `sync`, `slides`, `video`…); `make-all-blank.sh`: the same in a
  blank ubuntu:24.04 container.
- `cast2mp4.sh`, `cast_speedup.py`, `callouts.py`: asciinema casts → MP4 (long stretches sped up,
  commands held on screen, key lines shown large from `callouts.tsv`); `need.sh`: installs what a step needs.
- `osmo/`: the recorders of the osmo-minioperator demos (2026-11) and their helpers.

Bench binaries are taken from the system (`/usr/local/bin`, packages of `ppa:pl4ystore/ppa`), never
from a source tree. The firmware images come from [bbaranoff/firmware](https://github.com/bbaranoff/firmware).
