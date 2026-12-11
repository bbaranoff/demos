#!/usr/bin/env bash
# Builds the demo2 images from scratch:
#   1. gr-gsm -c3 (.deb) in a frozen ubuntu:jammy-20260810, tested on a fresh container;
#   2. calypso-demo2:c3 = osmo_egprs Dockerfile @ 8303f98 + minimal replacements (make_dockerfile.py),
#      QEMU = bbaranoff/qemu @ 5bce089 (what RELEASE-0.1 pointed to at the build of the time);
#   3. calypso-demo2:rec = 2 + asciinema + scenario.
# Requirements: Docker, git, python3. Usage: ./build.sh [--no-cache]
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd); cd "$HERE"
NC=${1:-}
OSMO_EGPRS_SHA=8303f986bb6320529e80ba4ac522183bb11de493
QEMU_SHA=5bce089b16bcebd40a5cd0202065adf33e4c9a12   # bbaranoff/qemu RELEASE-0.1; its tree = the archived main (c3 state) of bbaranoff/qemu (pinned in make_dockerfile.py)
DEB=gr-gsm_1.0.0~20250607.git71e9630-c3_amd64.deb
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT

echo "== 1/3 gr-gsm -c3"
docker build $NC --target out --output "type=local,dest=$W/grgsm" gr-gsm
test -f "$W/grgsm/test-ok"
sha256sum "$W/grgsm/$DEB"

echo "== 2/3 context osmo_egprs @ ${OSMO_EGPRS_SHA:0:7} (QEMU: bbaranoff/qemu @ ${QEMU_SHA:0:7})"
git init -q "$W/osmo_egprs"; git -C "$W/osmo_egprs" fetch -q --depth 1 https://github.com/bbaranoff/osmo_egprs "$OSMO_EGPRS_SHA"
mkdir -p "$W/ctx"; git -C "$W/osmo_egprs" archive FETCH_HEAD | tar -x -C "$W/ctx"
mkdir -p "$W/ctx/c3"
cp "$W/grgsm/$DEB" "$W/ctx/c3/"
cp "$W/ctx/Dockerfile" "$HERE/Dockerfile.era"
python3 -I make_dockerfile.py "$W/ctx/Dockerfile" "$W/ctx/Dockerfile.demo2"
mv "$W/ctx/Dockerfile.demo2" "$W/ctx/Dockerfile"; cp "$W/ctx/Dockerfile" "$HERE/Dockerfile.demo2"
diff -u "$HERE/Dockerfile.era" "$HERE/Dockerfile.demo2" > "$HERE/Dockerfile.c3.diff" || true

echo "== 3/3 images"
docker build $NC -t calypso-demo2:c3 "$W/ctx"
cp ../scenario.sh "$W/scenario.sh"; cp Dockerfile.rec "$W/Dockerfile.rec"
docker build $NC -t calypso-demo2:rec -f "$W/Dockerfile.rec" "$W"
docker image inspect -f '{{.Id}}' calypso-demo2:c3 calypso-demo2:rec
