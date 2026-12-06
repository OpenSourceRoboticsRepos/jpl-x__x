# CLAUDE.md

## What this is

`jpl-x/x` ("the X library", JPL, Nov 2020): a generic C++ library for vision-based navigation
(xVIO: hybrid SLAM-MSCKF tightly-coupled filter, with range / sun-sensor updates). It is a
catkin package (`package.xml`, `CMakeLists.txt`) with no executable of its own; the ROS front-end
lives in `jpl-x/x_vio_ros`.

It is listed as the code of the RAL 2022 paper *Data-Efficient Collaborative Decentralized
Thermal-Inertial Odometry* (Polizzi et al.), but this repository only contains the single-agent
xVIO baseline. The paper's method (photometric calibration of thermal images, VLAD
request/response communication, covariance-intersection MSCKF-MSCKF / SLAM-SLAM updates) is
released in the companion forks `jpl-x/x_multi_agent` (library, CMake options
`PHOTOMETRIC_CALI`, `MULTI_UAV`, `REQUEST_COMM`, `GT_DEBUG`) and `jpl-x/x_multi_agent_ros` (ROS 1
node). Datasets: https://rpg.ifi.uzh.ch/xctio.html (Mars Yard thermal, Inveraray castle visual).

## Build (native)

ROS Noetic / Melodic, OpenCV >= 3.3.1, Eigen3. In a catkin workspace with `x` and `x_vio_ros`:
`catkin build x_vio_ros`. Build switches are at the top of `CMakeLists.txt` (`DUAL_THREAD`,
`VERBOSE`, `TIMING`, `UNIT_TESTS`).

## Architecture

- `include/x/ekf`, `src/x/ekf`: generic EKF (state, state buffer, IMU propagator, updater).
- `include/x/vio`, `src/x/vio`: VIO class (`vio.h`), state/track managers, MSCKF, SLAM,
  MSCKF-SLAM, range and solar updates.
- `include/x/vision`, `src/x/vision`: camera model (FOV distortion), tiled images, KLT/FAST
  tracker, triangulation.
- `include/x/common`: Eigen plugin and types.

## Docker (replication)

`Dockerfile` (ROS Noetic, CPU only) builds two catkin workspaces:

- `/ws_x`: this repo + `x_vio_ros@620b790` -> upstream rostest `test_vio.test` on the xVIO
  example bag (`docker/run_xvio_test.sh`).
- `/opt/x` + `/ws_ma`: `x_multi_agent@672f5bb` (Ceres 2.0.0 and NLopt 2.7.1 built from source,
  g++-10, all collaborative options ON) + `x_multi_agent_ros@a1a3cbd` -> the paper's
  collaborative thermal demo on the Mars Yard bag (`docker/run_ctio_demo.sh`, `docker/ctio.launch`):
  UAV0 alone, UAV1 alone, then UAV0+UAV1 collaborating; ATE vs. mocap via `docker/eval_traj.py`,
  inter-UAV traffic via `docker/comm_stats.py`.

```
docker/fetch_data.sh /path/to/data          # xVIO bag (~1 GB) + first 1.6 GB of the Mars Yard bag
docker build --progress=plain -t osrr/jpl-x__x:demo .
docker run --rm --cpus=3 --name osrr_xctio -e ROS_DOMAIN_ID=286 -v /path/to/data:/data osrr/jpl-x__x:demo
```

ROS master runs on port 11300+ROS_DOMAIN_ID. The default command prints `[demo] RESULT: PASS|FAIL`.
