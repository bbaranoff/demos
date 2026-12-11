# gr-gsm -c3 : bkerler/gr-gsm épinglé + patch SCHBSIC de la démo shunt (osmo_egprs @ 8303f98),
# empaqueté contre le gnuradio natif d Ubuntu 22.04.
#   docker build --no-cache --target out --output type=local,dest=./out .
ARG GRGSM_REPO=https://github.com/bkerler/gr-gsm
ARG GRGSM_SHA=71e9630ecda0aa3ba2bd22b76f7e2424cb6e6c31
ARG DEB_VERSION=1.0.0~20250607.git71e9630-c3

# Base et apt figés comme la démo : image jammy du 2026-08-10, archive Ubuntu datée du 2026-08-28.
FROM ubuntu:jammy-20260810@sha256:2edbbc5dc405e9612ba3584ce95480277e3eb374407b5505fe26f17df77c7dbc AS certs
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates

FROM ubuntu:jammy-20260810@sha256:2edbbc5dc405e9612ba3584ce95480277e3eb374407b5505fe26f17df77c7dbc AS build
COPY --from=certs /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/ca-certificates.crt
RUN sed -i -E 's#http://(archive|security).ubuntu.com/ubuntu/?#https://snapshot.ubuntu.com/ubuntu/20260828T202404Z/#' /etc/apt/sources.list
ARG GRGSM_REPO GRGSM_SHA DEB_VERSION
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
        ca-certificates git build-essential cmake pkg-config dpkg-dev \
        gnuradio-dev=3.10.1.1-2 gnuradio=3.10.1.1-2 \
        python3-dev pybind11-dev python3-numpy libfmt-dev libspdlog-dev \
        libboost-dev libgmp-dev liborc-0.4-dev file libosmocore-dev \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /src
RUN git init -q gr-gsm && git -C gr-gsm remote add origin "$GRGSM_REPO" \
    && git -C gr-gsm fetch -q --depth 1 origin "$GRGSM_SHA" \
    && git -C gr-gsm checkout -q FETCH_HEAD \
    && test "$(git -C gr-gsm rev-parse HEAD)" = "$GRGSM_SHA"
COPY patches/ /src/patches/
# Archive des sources correspondantes (GPL) : arbre au hash exact + patchs appliqués.
RUN mkdir -p /out \
    && git -C gr-gsm archive --format=tar.gz --prefix=gr-gsm-$GRGSM_SHA/ -o /out/gr-gsm-$GRGSM_SHA.tar.gz HEAD \
    && cp -r /src/patches /out/patches \
    && for f in COPYING LICENSE; do [ -f gr-gsm/$f ] && cp gr-gsm/$f /out/$f || true; done \
    && git -C gr-gsm apply /src/patches/*.patch
RUN cmake -S gr-gsm -B gr-gsm/build -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr \
        -DENABLE_DOXYGEN=OFF -DENABLE_GRCC=OFF -DGR_PYTHON_DIR=/usr/lib/python3/dist-packages \
    && cmake --build gr-gsm/build -j"$(nproc)" \
    && DESTDIR=/pkg cmake --install gr-gsm/build
# Paquet .deb : dépendances calculées par dpkg-shlibdeps, gnuradio épinglé sur la 3.10.1.
RUN mkdir -p /pkg/DEBIAN /tmp/shl/debian && cd /tmp/shl \
    && printf 'Source: gr-gsm\n' > debian/control \
    && SHLIBS=$(dpkg-shlibdeps -O -l/pkg/usr/lib -l/pkg/usr/lib/x86_64-linux-gnu \
         $(find /pkg -type f \( -name '*.so*' -o -perm -u+x \) -exec sh -c 'file -b "$1" | grep -q ELF && echo "$1"' _ {} \; 2>/dev/null) 2>/dev/null \
         | sed -n 's/^shlibs:Depends=//p') \
    && SIZE=$(du -sk /pkg/usr | cut -f1) \
    && printf '%s\n' \
        "Package: gr-gsm" \
        "Version: $DEB_VERSION" \
        "Architecture: amd64" \
        "Maintainer: qemu-calypso demo <noreply@localhost>" \
        "Installed-Size: $SIZE" \
        "Depends: ${SHLIBS:+$SHLIBS, }python3-numpy, gnuradio (>= 3.10.1), gnuradio (<< 3.10.2), gr-osmosdr (>= 0.2.3)" \
        "Section: comm" \
        "Priority: optional" \
        "Homepage: https://github.com/bkerler/gr-gsm" \
        "Description: GNU Radio blocks for GSM (bkerler fork, -c3 build for qemu-calypso demo)" \
        " Built from bkerler/gr-gsm @ $GRGSM_SHA with grgsm-receiver-publish-bsic-fn.patch" \
        " (receiver prints SCHBSIC <bsic> <fn> <toa>), against Ubuntu 22.04 gnuradio 3.10.1.1." \
        > /pkg/DEBIAN/control \
    && cat /pkg/DEBIAN/control \
    && dpkg-deb --root-owner-group --build /pkg /out/gr-gsm_${DEB_VERSION}_amd64.deb

# Test : conteneur 22.04 neuf, installation par apt, import Python, SCHBSIC présent.
FROM ubuntu:jammy-20260810@sha256:2edbbc5dc405e9612ba3584ce95480277e3eb374407b5505fe26f17df77c7dbc AS test
COPY --from=certs /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/ca-certificates.crt
RUN sed -i -E 's#http://(archive|security).ubuntu.com/ubuntu/?#https://snapshot.ubuntu.com/ubuntu/20260828T202404Z/#' /etc/apt/sources.list
ARG DEB_VERSION
ENV DEBIAN_FRONTEND=noninteractive
COPY --from=build /out/gr-gsm_${DEB_VERSION}_amd64.deb /tmp/
RUN apt-get update && apt-get install -y --no-install-recommends /tmp/gr-gsm_${DEB_VERSION}_amd64.deb \
    && dpkg-query -W gr-gsm gnuradio \
    && python3 -c "from gnuradio import gr, gsm; print('gnuradio', gr.version(), '- gr-gsm import OK', gsm.__file__)" \
    && grgsm_decode --help >/dev/null \
    && grep -c SCHBSIC "$(python3 -c 'import glob;print(glob.glob("/usr/lib/x86_64-linux-gnu/libgnuradio-gsm*.so*")[0])')" \
    && touch /tmp/test-ok

FROM scratch AS out
COPY --from=build /out/ /
COPY --from=test /tmp/test-ok /test-ok
