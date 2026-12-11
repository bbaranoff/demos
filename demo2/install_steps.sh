#!/usr/bin/env bash
# Steps recorded by record_install.sh: install from a Docker without cache up to the call + voice.
set -euo pipefail
export LC_ALL=C.UTF-8 BUILDKIT_PROGRESS=plain
cd "$(dirname "$0")"
echo "T_OUT0=$(date +%s.%N)" > logs/demo2-install-times.env
run() { printf '\n\033[1;32mroot@host:%s#\033[0m %s\n' "$(pwd | sed "s|^$HOME|~|")" "$*"; eval "$@"; }
run 'docker --version'
run 'docker images --format "{{.Repository}}:{{.Tag}}" | grep "^calypso-demo2" || echo "no calypso-demo2 image"'
run 'build/build.sh --no-cache'
run './run.sh'
