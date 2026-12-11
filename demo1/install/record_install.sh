#!/usr/bin/env bash
# Runs in the container: records the full install, exports the log, notes the versions.
set -uo pipefail
mkdir -p /root/casts /root/logs
asciinema rec --overwrite -q -i 2 --cols 80 --rows 24 \
  -c /root/install_steps.sh /root/casts/install.cast
asciinema cat /root/casts/install.cast | sed 's/\r$//' > /root/logs/install.log
{
  echo "date_utc:          $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "image:             ${IMAGE_TAG:-?} ${IMAGE_ID:-?}"
  echo "base_image:        ${BASE_DIGEST:-ubuntu:24.04}"
  echo "virt_calypso:      $(git -C /root/virt_calypso remote get-url origin) @ $(git -C /root/virt_calypso rev-parse HEAD)"
  echo "qemu:              $(git -C /root/qemu remote get-url origin) @ $(git -C /root/qemu rev-parse HEAD)"
  echo "qemu_version:      $(/root/qemu/build/qemu-system-arm --version | head -1)"
  echo "firmware sha256:   $(sha256sum /root/virt_calypso/compal_e88/hello_world.highram.elf | cut -d' ' -f1)"
  echo "asciinema:         $(asciinema --version)"
  echo "gcc:               $(gcc --version | head -1)"
  echo "install.cast sha256: $(sha256sum /root/casts/install.cast | cut -d' ' -f1)"
} > /root/casts/INSTALL_VERSIONS.txt
rc=0
for s in "TRX bridge ready" "QEMU CALYPSO LOADER ALIVE" "entering interrupt loop"; do
  grep -qF "$s" /root/logs/install.log && echo "OK     $s" || { echo "MISSING $s"; rc=1; }
done
exit $rc
