#!/bin/bash
# Collaborative decentralized thermal-inertial odometry (RAL 2022, jpl-x/x_multi_agent[_ros])
# on the real thermal Mars Yard bag (2 UAVs). Runs MODE=both (default):
#   single0 / single1 : UAV0 or UAV1 alone (no partner -> no collaborative updates)
#   collab            : UAV0 + UAV1 exchanging RequestUAV (VLAD) / MessageUAV (keyframes)
# MODE=both (default) runs all three; MODE=collab or MODE=single runs a subset.
# UAV0_OVERRIDE=1 loads docker/uav0_alt.yaml on top of the released UAV0 parameters.
# then evaluates every estimate against /UAVi/true_pose (motion capture).
set -u
source /docker/common.sh
source /ws_ma/devel/setup.bash
BAG=${CTIO_BAG:-$(ls /data/mars_yard_duo_tf*.bag 2>/dev/null | head -1)}
[ -f "$BAG" ] || { echo "[ctio] missing /data/mars_yard_duo_tf*.bag (see docker/fetch_data.sh)"; exit 2; }
RATE=${RATE:-0.1};  # pass criterion: every agent ATE RMSE < MAX_ATE (default 1 m)
 START=${START:-9}; DURATION=${DURATION:-23}; MODE=${MODE:-both}
OUT=${OUT:-/tmp/out}; mkdir -p $OUT
ok=1

run_one() {  # $1 = label, $2 $3 = run UAV0 / UAV1 (1/0)
  local label=$1 a0=$2 a1=$3
  echo "[ctio] === $label: uav0=$a0 uav1=$a1 bag=$(basename $BAG) -s $START -u $DURATION -r $RATE ==="
  start_master || return 1
  rosparam set /use_sim_time true
  roslaunch /docker/ctio.launch uav0:=$a0 uav1:=$a1 uav0_override:=${UAV0_OVERRIDE:-0} > $OUT/ctio_${label}_nodes.log 2>&1 &
  local LPID=$!
  sleep 8
  rosbag record -O $OUT/ctio_${label}.bag -e '/UAV[0-9]/pose_with_cov_image_rate|/UAV[0-9]/true_pose|/UAV[0-9]/request|/UAV[0-9].*message' \
      __name:=rec_ctio > /dev/null 2>&1 &
  sleep 3
  local topics="" uavs=""
  [ $a0 = 1 ] && { topics="$topics /UAV0/imu /UAV0/image_raw /UAV0/true_pose"; uavs="$uavs 0"; }
  [ $a1 = 1 ] && { topics="$topics /UAV1/imu /UAV1/image_raw /UAV1/true_pose"; uavs="$uavs 1"; }
  local t0=$(date +%s)
  rosbag play -q --clock -s $START -u $DURATION -r $RATE $BAG --topics $topics
  echo "[ctio] $label playback took $(( $(date +%s) - t0 )) s wall (load: $(cut -d' ' -f1-3 /proc/loadavg))"
  sleep 5
  rosnode kill /rec_ctio >/dev/null 2>&1; sleep 3
  kill -INT $LPID 2>/dev/null; sleep 5; kill -9 $LPID 2>/dev/null
  stop_master
  grep -E "Subscribed to|Created publisher|process has died|Segmentation|terminate called|what\(\)" $OUT/ctio_${label}_nodes.log | sort | uniq -c | head -20
  for u in $uavs; do
    python3 /docker/eval_traj.py --bag $OUT/ctio_${label}.bag --est /UAV$u/pose_with_cov_image_rate \
        --gt topic:/UAV$u/true_pose --name "${label}_UAV$u" --csv $OUT/ctio_${label}_UAV$u.csv --max-ate ${MAX_ATE:-1.0} --min-duration $(python3 -c "print(0.8*$DURATION)") || ok=0
  done
  python3 /docker/comm_stats.py $OUT/ctio_${label}.bag | tee $OUT/ctio_${label}_comm.txt
  if [ $a0 = 1 ] && [ $a1 = 1 ] && ! grep -q "MessageUAV" $OUT/ctio_${label}_comm.txt; then
    echo "[ctio] $label: no MessageUAV exchanged"; ok=0; fi
}

if [ "$MODE" = single ] || [ "$MODE" = both ]; then run_one single0 1 0; run_one single1 0 1; fi
if [ "$MODE" = collab ] || [ "$MODE" = both ]; then run_one collab 1 1; fi

if [ $ok = 1 ]; then echo "[ctio] RESULT: PASS"; exit 0; fi
echo "[ctio] RESULT: FAIL"; exit 1
