#!/bin/bash
# xVIO = THIS repository (jpl-x/x) + jpl-x/x_vio_ros: upstream rostest `test_vio.test`
# (plays circle_high_vel_restamped.bag at 1x, checks final position error <= 0.4 m),
# plus our trajectory evaluation of the recorded estimate vs. Vicon ground truth.
set -u
source /docker/common.sh
source /ws_x/devel/setup.bash
export XVIO_DATASET_DIR=${XVIO_DATASET_DIR:-/data}
BAG=$XVIO_DATASET_DIR/circle_high_vel_restamped.bag
[ -f "$BAG" ] || { echo "[xvio] missing $BAG (see docker/fetch_data.sh)"; exit 2; }
OUT=${OUT:-/tmp/out}; mkdir -p $OUT
start_master || exit 1
rosbag record -O $OUT/xvio_run.bag /x_vio/pose_with_cov_image_rate /tf __name:=rec_xvio > /dev/null 2>&1 &
sleep 2
cd /ws_x
rostest --reuse-master x_vio_ros test_vio.test 2>&1 | tee $OUT/xvio_rostest.log \
  | grep -E "SUMMARY|RESULT|TESTS|ERRORS|FAILURES|positionAccuracy|Failure|Expected|Which is"
rc=${PIPESTATUS[0]}
rosnode kill /rec_xvio >/dev/null 2>&1; sleep 3
stop_master
python3 /docker/eval_traj.py --bag $OUT/xvio_run.bag \
   --est /x_vio/pose_with_cov_image_rate --gt tf:world:Pose_vicon --name xVIO_circle_high_vel
if ! grep -q "RESULT: SUCCESS" $OUT/xvio_rostest.log || [ $rc -ne 0 ]; then
  echo "[xvio] rostest: FAIL (rc=$rc)"; exit 1; fi
echo "[xvio] rostest: PASS"; exit 0
