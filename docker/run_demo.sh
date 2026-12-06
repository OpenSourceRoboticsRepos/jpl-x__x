#!/bin/bash
# Runs both demos: (1) xVIO rostest of THIS repo, (2) collaborative thermal demo (x_multi_agent).
set -u
r1=FAIL; r2=FAIL
/docker/run_xvio_test.sh && r1=PASS
/docker/run_ctio_demo.sh && r2=PASS
echo "[demo] xVIO (jpl-x/x) rostest: $r1 ; collaborative thermal (x_multi_agent): $r2"
if [ "$r1" = PASS ] && [ "$r2" = PASS ]; then echo "[demo] RESULT: PASS"; exit 0; fi
echo "[demo] RESULT: FAIL"; exit 1
