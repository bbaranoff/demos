#!/usr/bin/env python3
"""Dockerfile.era (osmo_egprs @ 8303f98) -> Dockerfile demo2: minimal replacements, each one checked."""
import sys
src, dst = sys.argv[1], sys.argv[2]
d = open(src, encoding="utf-8").read()
SNAP = "20260828T202404Z"

def rep(old, new, count=1):
    global d
    n = d.count(old)
    if n != count:
        sys.exit(f"EXPECTED {count} occurrence(s), found {n}:\n{old}")
    d = d.replace(old, new)

# 1. apt-fast pinned, then apt frozen on the Ubuntu archive of 2026-08-28 (time of commit 8303f98)
rep("https://raw.githubusercontent.com/ilikenwf/apt-fast/master/apt-fast \\",
    "https://raw.githubusercontent.com/ilikenwf/apt-fast/1f55b476b568f8589df8c040c2c1afd4a2384c4f/apt-fast \\")
rep("https://raw.githubusercontent.com/ilikenwf/apt-fast/master/apt-fast.conf ; } \\",
    "https://raw.githubusercontent.com/ilikenwf/apt-fast/1f55b476b568f8589df8c040c2c1afd4a2384c4f/apt-fast.conf ; } \\")
BASE = "ubuntu:jammy-20260810@sha256:2edbbc5dc405e9612ba3584ce95480277e3eb374407b5505fe26f17df77c7dbc"
rep("FROM ubuntu:22.04 AS osmocom-nitb\n",
    "# [c3] pinned base: last jammy image published before the build of the time (2026-08-18).\n"
    "#      certs stage: only the CA bundle, so that apt talks HTTPS (verified) to the dated archive.\n"
    f"FROM {BASE} AS certs\n"
    "RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates\n\n"
    f"FROM {BASE} AS osmocom-nitb\n"
    "COPY --from=certs /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/ca-certificates.crt\n")
rep("RUN apt-get update && apt-get install -y --no-install-recommends \\\n        aria2 curl ca-certificates \\\n",
    "# [c3] frozen apt: Ubuntu archive dated at the build of the time (osmo_egprs 8303f98, 2026-08-28 20:24 UTC)\n"
    f"RUN sed -i -E 's#http://(archive|security).ubuntu.com/ubuntu/?#https://snapshot.ubuntu.com/ubuntu/{SNAP}/#' /etc/apt/sources.list \\\n"
    "    && grep -v '^#' /etc/apt/sources.list | grep -q snapshot.ubuntu.com\n"
    "RUN apt-get update && apt-get install -y --no-install-recommends \\\n        aria2 curl ca-certificates \\\n")

# 2. clones pinned at 2026-08-28
rep("    git clone https://gitea.osmocom.org/osmocom/gapk osmo-gapk && \\\n    cd osmo-gapk && \\\n",
    "    git clone https://gitea.osmocom.org/osmocom/gapk osmo-gapk && \\\n    cd osmo-gapk && git checkout beabd023aa5827c0e6428850f1f20ac5a7e5bfe5 && \\\n")
rep("    git clone https://gitea.osmocom.org/phone-side/osmocom-bb && \\\n",
    "    git clone https://gitea.osmocom.org/phone-side/osmocom-bb && \\\n    git -C ${ROOT}/osmocom-bb checkout 6fef14bc6dbdd0370ce1cfff856fc6b10827db50 && \\\n")
rep("RUN git clone https://github.com/bbaranoff/firmware /opt/GSM/firmware\n",
    "RUN git clone https://github.com/bbaranoff/firmware /opt/GSM/firmware && git -C /opt/GSM/firmware checkout c2943190c139e2d5bdfcd88b4c6ebdcbd53474b6\n")
rep("    git clone https://gitea.osmocom.org/themwi/gsup-smsc-proto && \\\n    cd gsup-smsc-proto && \\\n",
    "    git clone https://gitea.osmocom.org/themwi/gsup-smsc-proto && \\\n    cd gsup-smsc-proto && git checkout cc7933884535a2086774904358336857baf08ae9 && \\\n")
rep("    wget -q https://www.freecalypso.org/pub/GSM/FreeCalypso/sms-coding-utils-latest.tar.bz2 && \\\n    tar xf sms-coding-utils-latest.tar.bz2 && \\\n",
    "    wget -q https://www.freecalypso.org/pub/GSM/FreeCalypso/sms-coding-utils-r1.tar.bz2 && \\\n"
    "    echo '008ca3b428f67ce385c5e124f71121534955aee025bd44bf94912f844f52ec53  sms-coding-utils-r1.tar.bz2' | sha256sum -c - && \\\n"
    "    tar xf sms-coding-utils-r1.tar.bz2 && \\\n")
rep("    && git clone https://gitea.osmocom.org/sdr/libosmo-dsp.git \\\n    && cd libosmo-dsp \\\n",
    "    && git clone https://gitea.osmocom.org/sdr/libosmo-dsp.git \\\n    && cd libosmo-dsp && git checkout f6f4d4a47a30cc50b5a27615ab9eec2c58ebbd29 \\\n")
rep("cd /opt/GSM/osmo_egprs && git checkout RELEASE-0.1\n",
    "cd /opt/GSM/osmo_egprs && git checkout 8303f986bb6320529e80ba4ac522183bb11de493\n")
rep("RUN git clone --branch jolly/testing --depth 1 \\\n        https://gitea.osmocom.org/phone-side/osmocom-bb.git \\\n        /opt/GSM/osmocom-bb-transceiver \\\n",
    "RUN git clone --branch jolly/testing \\\n        https://gitea.osmocom.org/phone-side/osmocom-bb.git \\\n        /opt/GSM/osmocom-bb-transceiver \\\n"
    "    && git -C /opt/GSM/osmocom-bb-transceiver checkout 9516a0e55f0c1d4a2f3bd875e97f460d7cb8d71a \\\n")
rep("RUN git clone --branch fixeria/burst_ind --depth 1 \\\n        https://gitea.osmocom.org/phone-side/osmocom-bb.git \\\n        /opt/GSM/osmocom-bb-burst_ind \\\n",
    "RUN git clone --branch fixeria/burst_ind \\\n        https://gitea.osmocom.org/phone-side/osmocom-bb.git \\\n        /opt/GSM/osmocom-bb-burst_ind \\\n"
    "    && git -C /opt/GSM/osmocom-bb-burst_ind checkout 967f71b7d14d74f8558f575f5a00cc7aada38fa2 \\\n")
rep('git clone https://github.com/bbaranoff/osmo-egprs-web /opt/osmo-egprs-web; fi\n',
    'git clone https://github.com/bbaranoff/osmo-egprs-web /opt/osmo-egprs-web && git -C /opt/osmo-egprs-web checkout 0884b14e76fc86cc77379bd9a3b30d1c810483c6; fi\n')
rep("RUN cd /opt/osmo-egprs-web && git pull\n",
    "# [c3] git pull removed: osmo-egprs-web stays pinned at 0884b14\n")

# 3. QEMU: the bbaranoff/qemu fork, pinned at the commit RELEASE-0.1 pointed to at the build of the time
#    (5bce089, 2026-08-28 22:19 +0200; osmo_egprs build 8303f98 at 22:24). Same tree as the archived main (c3 state) of bbaranoff/qemu.
rep("    && git checkout RELEASE-0.1 \\\n    && python3 -m venv /root/.venv-qemu \\\n",
    "    && git checkout 5bce089b16bcebd40a5cd0202065adf33e4c9a12 \\\n    && python3 -m venv /root/.venv-qemu \\\n")
rep("    && pip install --no-cache-dir tomli \\\n", "    && pip install --no-cache-dir tomli==2.0.1 \\\n")

# 4. gnuradio: native jammy packages + gr-gsm -c3 instead of the gist (gnuradio maint-3.10 not pinned)
old_gr = d[d.index("RUN sed -nE 's|^deb (http\\S+)"):d.index("COPY opt-gsm/. /opt/GSM/")]
d = d.replace(old_gr,
    "# [c3] GNU Radio: frozen native Ubuntu 22.04 packages + gr-gsm -c3 (bkerler 71e9630 + SCHBSIC patch)\n"
    "#      instead of the gist that built unpinned gnuradio maint-3.10, gr-osmosdr and gr-gsm.\n"
    "#      /root/.env stays the python qemu-src expects (run_modules, si_bridge): system venv.\n"
    "COPY c3/gr-gsm_1.0.0~20250607.git71e9630-c3_amd64.deb /tmp/\n"
    "RUN apt-get update && apt-get install -y --no-install-recommends \\\n"
    "        gnuradio=3.10.1.1-2 gr-osmosdr=0.2.3-5build2 python3-matplotlib \\\n"
    "        /tmp/gr-gsm_1.0.0~20250607.git71e9630-c3_amd64.deb \\\n"
    "    && apt-mark hold gnuradio gr-osmosdr gr-gsm \\\n"
    "    && rm -rf /var/lib/apt/lists/* \\\n"
    "    && python3 -m venv --system-site-packages /root/.env \\\n"
    "    && for b in /usr/bin/grgsm_*; do ln -sf \"$b\" /root/.env/bin/; done \\\n"
    "    && /root/.env/bin/python3 -c 'from gnuradio import gr, gsm; import osmosdr; print(\"gr-gsm OK\", gr.version())'\n\n"
    "RUN echo 'source ~/.env/bin/activate' >> ~/.bashrc\n\n")

# 4b. osmo-pcu as root, like osmo-ggsn and osmo-sgsn just above: as the osmocom user,
#     connect() on /tmp/pcu_bts (root socket, srwxr-xr-x) fails with EACCES, the BTS never sees
#     a PCU, the NSE stays "Dependency" and no NS comes up towards the SGSN.
rep("    sed -i 's/User=osmocom/User=root/g' /lib/systemd/system/osmo-sgsn.service && \\\n",
    "    sed -i 's/User=osmocom/User=root/g' /lib/systemd/system/osmo-sgsn.service && \\\n"
    "    sed -i 's/User=osmocom/User=root/g' /lib/systemd/system/osmo-pcu.service && \\\n")

# 5. steps of Dockerfile.run (osmocom-run image), without the git pulls
rep("STOPSIGNAL SIGRTMIN+3\n",
    "# [c3] ex-Dockerfile.run (osmocom-run), git pulls removed: everything is pinned above\n"
    "COPY scripts/* /etc/osmocom/\nCOPY scripts/entrypoint.sh /scripts/\nCOPY configs/*.conf /etc/asterisk/\n"
    "COPY configs/*.cfg configs/sms-routing.conf /etc/osmocom/\nCOPY configs/mobile.cfg /root/.osmocom/bb/mobile.cfg\n"
    "COPY configs/asound.conf /etc/\nENV PONT_PY=/opt/GSM/osmo_egprs/pont/pont.py\nRUN chmod +x /etc/osmocom/*.sh\n"
    "# [c3] 600: Playback(silence/5) between Answer() and Playback(demo-echotest). Measured: the downlink\n"
    "#      is only up 2.3 to 3.9 s after answer; without a wait, the first two\n"
    "#      seconds of the message are lost before gsm_audio. No Wait(): it sends no\n"
    "#      RTP frame, and the bridge disarms the TCH after 3 s without a downlink block (TCH_DL_SILENCE_S).\n"
    "#      The played silence keeps frames flowing. Template + active copy.\n"
    "RUN for f in /opt/GSM/osmo_egprs/configs/extensions.conf /etc/asterisk/extensions.conf; do \\\n"
    "      sed -i '/^exten => 600,1,NoOp(=== GSM -> ECHO TEST/{n;s/^ same => n,Answer()$/ same => n,Answer()\\n same => n,Playback(silence\\/5)/}' \"$f\" \\\n"
    "      && grep -A2 '^exten => 600,1,NoOp(=== GSM -> ECHO TEST' \"$f\" | grep -q 'Playback(silence/5)' || exit 1; done\n"
    "RUN ln -sf /etc/osmocom/osmo-disclaimer.sh /etc/osmo-disclaimer.sh && \\\n"
    "    { grep -q '### osmo-disclaimer ###' /root/.bashrc || \\\n"
    "      printf '%s\\n' '' \\\n        '### osmo-disclaimer ###' \\\n"
    "        '[ -z \"${OSMO_DISCLAIMER_SHOWN:-}\" ] && [ -t 1 ] && . /etc/osmo-disclaimer.sh' \\\n"
    "        '### end osmo-disclaimer ###' >> /root/.bashrc; }\n\n"
    "STOPSIGNAL SIGRTMIN+3\n")
rep('ENTRYPOINT ["/etc/osmocom/entrypoint.sh"]\n', 'ENTRYPOINT ["/scripts/entrypoint.sh"]\n')
rep('CMD ["/bin/bash"]', 'CMD ["bash"]')

open(dst, "w", encoding="utf-8").write(d)
print("ok", dst)
