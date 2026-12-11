#!/usr/bin/env bash
# Install of virt_calypso on Ubuntu 24.04, command by command (replayed under asciinema).
set -euo pipefail
VIRT_CALYPSO_SHA=b2bace056f1a2b03c1befc378ba934f0278d18af
QEMU_SHA=f71afb409a87c4ecd0f9d63a5963eb645dfab780
run() { printf '\n\033[1;32mroot@ubuntu-24.04:%s#\033[0m %s\n' "$(pwd | sed "s|^$HOME|~|")" "$*"; eval "$@"; }

cd /root
run cat /etc/os-release \| head -2
run apt-get update -q
run apt-get install -y -q --no-install-recommends ca-certificates git build-essential pkg-config \
    python3 python3-venv ninja-build flex bison libglib2.0-dev libpixman-1-dev zlib1g-dev libfdt-dev
run git init -q qemu
run git -C qemu remote add origin https://github.com/qemu/qemu
run git -C qemu fetch --depth 1 origin $QEMU_SHA
run git -C qemu checkout -q FETCH_HEAD
run git -C qemu log --oneline -1
run git init -q virt_calypso
run git -C virt_calypso remote add origin https://github.com/bbaranoff/virt_calypso
run git -C virt_calypso fetch --depth 1 origin $VIRT_CALYPSO_SHA
run git -C virt_calypso checkout -q FETCH_HEAD
run git -C virt_calypso rev-parse HEAD
run cd virt_calypso
run ./install.sh ~/qemu
run cd ~/qemu
run mkdir build
run cd build
run ../configure --target-list=arm-softmmu
run ninja
run ./qemu-system-arm -M help \| grep calypso
run cd ~/virt_calypso
run timeout --foreground 30 ./boot.sh \|\| true
