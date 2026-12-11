#!/usr/bin/env bash
docker exec -it omo-dsp-rec bash -c 'cd /opt/GSM/osmo-minioperator; echo "$ INSNS=120000 ./run-dsp.sh && ./verif.sh"; INSNS=120000 ./run-dsp.sh && ./verif.sh; echo $? > /tmp/verdict.rc'
sleep 8
tmux -L omo-dsp-rec kill-server
