---
venue: RAL
year: 2022
repo: jpl-x__x
url: https://github.com/jpl-x/x
commit: 56ca676
paper: Data-Efficient Collaborative Decentralized Thermal-Inertial Odometry
languages: C++
ros: ROS 1 Noetic
upstream_docker: none
replication_files: CLAUDE.md, Dockerfile, docker/run_demo.sh, docker/run_xvio_test.sh, docker/run_ctio_demo.sh, docker/ctio.launch, docker/common.sh, docker/eval_traj.py, docker/comm_stats.py, docker/fetch_data.sh, docker/uav0_alt.yaml
base_image: ros:noetic-perception-focal
gpu_required: "no"
data: downloaded xVIO example bag (0.99 GB, Google Drive) + first 1.6 GB of the 3.9 GB thermal Mars Yard bag (UZH RPG)
demo: (1) upstream rostest of this repo (xVIO) on the xVIO example bag; (2) companion repos x_multi_agent(_ros) on the real thermal Mars Yard bag, UAV0 alone, UAV1 alone, UAV0+UAV1 collaborating, ATE vs mocap and inter-UAV traffic
run_command: docker build --progress=plain -t osrr/jpl-x__x:demo . && docker run --rm --cpus=3 --name osrr_xctio -e ROS_DOMAIN_ID=286 -v /path/to/data:/data osrr/jpl-x__x:demo
result: partial
result_detail: "xVIO rostest (this repo) PASS, ATE 0.114 m on 47 m; collaborative thermal (x_multi_agent) Mars Yard 23 s: independent UAV0 0.45 m (paper 0.19; diverged 1/3 runs), UAV1 0.09 m (paper 0.062); collaborative UAV0 diverged 2/2 at r=0.1 and 0.61 m at r=0.03, UAV1 0.25-0.76 m, crashed (anchor_idx < 0) at r=0.03 (paper 0.161/0.044); RequestUAV 2.05 kB and MessageUAV ~200 kB as in paper; RESULT: FAIL"
fixes: collaborative code is in jpl-x/x_multi_agent + x_multi_agent_ros (built from pinned commits); Ceres 2.0.0 and NLopt 2.7.1 built from source (focal too old); author home paths NLopt_DIR/Ceres_DIR satisfied with /usr/local prefix symlinks; vocabulary_path overridden in own launch (upstream points to author home; vio_multi_thermal.launch nr=2 includes a missing vio_thermal.launch); thermal bag truncated to 1.6 GB and rosbag-reindexed (window 9-32 s instead of 9-50 s)
image_size: 4.45 GB
build_minutes: 8
work_minutes: 110
date: "2026-12-06"
---

## Summary

`jpl-x/x` (master, Nov 2020) is only the generic single-agent xVIO library; it contains no collaborative,
multi-UAV, photometric-calibration or VLAD code (grep for collab/multi/thermal/VLAD finds nothing). The
paper's method was released afterwards in two companion forks of the same organisation:
`jpl-x/x_multi_agent` (library, "This is the code for the paper Data-Efficient Collaborative Decentralized
Thermal-Inertial Odometry", CMake options `PHOTOMETRIC_CALI`, `MULTI_UAV`, `REQUEST_COMM`) and
`jpl-x/x_multi_agent_ros` (ROS 1 node, launch files, per-UAV parameters). The datasets are public at
https://rpg.ifi.uzh.ch/xctio.html (no sign-up).

One Docker image (ROS Noetic, CPU only) builds both: (1) this repository with `x_vio_ros`, whose upstream
rostest passes on the xVIO example bag (final position error under 0.4 m, ATE 0.114 m over a 47 m path);
(2) `x_multi_agent` + `x_multi_agent_ros` with every collaborative option enabled, run on the real thermal
Mars Yard bag. The collaborative pipeline works end to end: the two agents find each other, exchange
2.05 kB RequestUAV (VLAD) messages at frame rate and about 200 kB MessageUAV keyframes (the paper gives
2.05 kB and 190.7 kB). The accuracy results do not match the paper. UAV1 alone gets an ATE of 0.09-0.11 m
(paper: 0.062 independent, 0.044 collaborative). UAV0 alone gets 0.45-0.48 m when it converges (paper
0.19), and it diverged in 1 of 3 runs with the released parameters. In every collaborative run on
3 CPUs, UAV0 diverged (tens of metres) and UAV1 got worse (0.25-0.76 m). So the paper's claim that
collaboration improves accuracy by up to 46 % was not reproduced.

## Repository

- `jpl-x/x` @ 56ca676 (2020-11-24): catkin package, `include/x/{ekf,vio,vision,common}`, `src/x/...`. No
  tests or executables of its own; the README points to the xWiki. The ROS wrapper `jpl-x/x_vio_ros` @ 620b790
  holds the rostest `test_vio.test` plus `utest.cpp` (final-position check against Vicon, tolerance 0.4 m).
- Collaborative method (not in this repo): `jpl-x/x_multi_agent` @ 672f5bb (2023-04-25; adds
  `photometric_calibration/`, `place_recognition/`, DBoW3, thermal and visual vocabularies, CI-EKF
  MSCKF-MSCKF / SLAM-SLAM updates) and `jpl-x/x_multi_agent_ros` @ a1a3cbd (2022-10-14). Its own Dockerfile
  needs a base image `viciopoli/base-env:amd64` and only builds the library, so I did not use it.
- Datasets (UZH): `mars_yard_duo_tf.bag` 3.85 GB (thermal, 2 UAVs, real), `inveraray_parallel.bag` 1.39 GB,
  `inveraray_around_4.bag` 5.18 GB (visual, simulated).

## Steps

1. Inspected the repository (9.8 kLOC, no collaborative code). Listed the jpl-x organisation with `gh repo list`,
   found `x_multi_agent(_ros)`, `x_vio_ros`, `x_events`, `x_evaluate`. Cloned the xWiki. It gives the xVIO
   example bag (Google Drive, downloadable without an account) and the rostest instructions.
2. Started the downloads (`curl`, ~1.5 MB/s from UZH). The thermal bag is 3.85 GB, over the 2 GB limit, so I
   downloaded only the first 1.6 GB with an HTTP range and ran `rosbag reindex` on it. The result is valid and
   covers t = 0-32.2 s. UAV1 data starts at 0.2 s and UAV0 data at 10.1 s (the README plays
   `-s 9 -u 41 -r 0.1`). I used `-s 9 -u 23 -r 0.1`, which is longer than the 20 s the paper's Table IV gives for
   Mars Yard. I also downloaded `inveraray_parallel.bag` in full but did not use it, because there was no time.
3. Dockerfile: `ros:noetic-perception-focal` + g++-10. I built Ceres 2.0.0 and NLopt 2.7.1 from source
   (`x_multi_agent` asks for these minimum versions; focal ships 1.14 and 2.6.1). The image has workspace
   `/ws_x` (this repo + x_vio_ros, `catkin build`, tests) and `/opt/x` + `/ws_ma` (x_multi_agent with
   `PHOTOMETRIC_CALI=MULTI_UAV=REQUEST_COMM=ON`, then x_multi_agent_ros with the same flags. An upstream issue
   warns that mismatched flags break it). All builds use 3 jobs.
4. First build error: `x_multi_agent_ros/CMakeLists.txt` hard-codes
   `set(NLopt_DIR /home/viciopoli/InstalledLibs/nlopt/lib/cmake/nlopt)` (same for Ceres). Symlinking only
   `lib/cmake` failed (`NLoptLibraryDepends.cmake:80 ... imported target references a file that does not exist`,
   because the import prefix is computed relative to the path). Fix: symlink the whole prefix
   `/home/viciopoli/InstalledLibs/{nlopt,Ceres} -> /usr/local`. One later rebuild failed once in the same step,
   with no visible error, and then succeeded on retry (probably a transient git clone failure). I then copied
   only the upstream sources into the image (not `docker/`), so editing the scripts no longer invalidates the
   build cache.
5. xVIO test (`docker/run_xvio_test.sh`): roscore on port 11586, `rostest --reuse-master x_vio_ros
   test_vio.test`, recording the estimate and `/tf` at the same time. `eval_traj.py` computes the unaligned RMSE
   and the position+yaw aligned ATE. It passed on the first run and gave identical numbers on a second run.
6. Collaborative demo (`docker/run_ctio_demo.sh`, `docker/ctio.launch`): my own launch file, because the
   upstream `vio_multi_thermal.launch` with `nr:=2` includes a `vio_thermal.launch` that does not exist, and
   `vocabulary_path` points to the author's home directory. The launch uses the released
   `UAV{0,1}_params_thermal.yaml` (their initial states match the bag's `true_pose` exactly) and overrides only
   the vocabulary path to `Vocabulary/thermal_voc_3_4_dbow3_calib.yaml`. The script plays the bag with
   `--clock` and only the UAV topics (the bag also contains `/clock`), records the estimates, `true_pose` and
   inter-UAV topics, and evaluates each agent. `comm_stats.py` counts the RequestUAV/MessageUAV bytes.
   Three configurations run in the same binary: UAV0 alone, UAV1 alone (no partner, so no collaborative
   update; this corresponds to the paper's "Independent Calibrated Ours" column), and UAV0+UAV1.
7. Observed: UAV0 alone diverged in its first run (heading wrong from about 1 s, 125 m ATE). A run with UAV1's
   photometric-tracker values for UAV0 (`docker/uav0_alt.yaml`, opt-in `UAV0_OVERRIDE=1`) converged
   (ATE 0.48 m). The final default run with the released values also converged (0.45 m), so the divergence is
   run-to-run non-determinism (multi-threaded filter), not just bad parameters. In collaborative mode, two
   agents on `--cpus=3` share the CPU: each node processed only 165-175 image updates, compared with ~430-480
   when alone, and logged `Buffer slot ... overwritten by IMU thread. Update measurement ... could not be
   applied` (12-16 times). UAV0 diverged in both collaborative runs at `-r 0.1`.
8. To rule out CPU starvation I reran the collaborative case at `-r 0.03` (767 s wall, load average 10-12, no
   dropped updates). UAV0 did not diverge this time but got an ATE of 0.608+-0.249 m, worse than alone. UAV1 crashed
   after 5 s, right after it received UAV0's MessageUAV:
   `terminate called after throwing an instance of 'std::runtime_error' what(): anchor_idx < 0`
   (`x_multi_agent/src/x/vio/multi_slam_update.cpp:83`, the SLAM-SLAM collaborative update). I then added a
   minimum-duration check to `eval_traj.py` so that a node that dies early fails the demo.

## Result

Final default run (`docker run ... osrr/jpl-x__x:demo`, all CPU, `--cpus=3`; host load average 7-18 during the
run, see timings):

```
[x_vio_ros.rosunit-unit_test_node/positionAccuracy][passed]
 * RESULT: SUCCESS   * TESTS: 1   * ERRORS: 0   * FAILURES: 0
[eval] xVIO_circle_high_vel: poses=2719 duration=90.7s gt_path=46.85m | unaligned RMSE=0.2128m final=0.3130m | ATE(posyaw-aligned) 0.1140+-0.0730m (RMSE 0.1354m)
[xvio] rostest: PASS
[ctio] single0 playback took 220 s wall (load: 6.94 9.62 10.93)
[eval] single0_UAV0: poses=478 duration=21.8s gt_path=4.72m | unaligned RMSE=0.6204m final=1.0491m | ATE(posyaw-aligned) 0.4505+-0.2044m (RMSE 0.4947m)
[comm] /UAV0/request (RequestUAV): 479 msgs, total 981.9 kB, mean 2.05 kB
[ctio] single1 playback took 231 s wall (load: 18.33 15.06 12.75)
[eval] single1_UAV1: poses=482 duration=22.9s gt_path=3.80m | unaligned RMSE=0.1356m final=0.2695m | ATE(posyaw-aligned) 0.0924+-0.0312m (RMSE 0.0975m)
[ctio] collab playback took 232 s wall (load: 9.91 11.34 11.68)
[eval] collab_UAV0: poses=165 duration=21.8s gt_path=4.70m | unaligned RMSE=89.7976m final=234.0053m | ATE(posyaw-aligned) 63.1600+-37.8076m (RMSE 73.6111m)
[eval] collab_UAV1: poses=250 duration=22.7s gt_path=3.61m | unaligned RMSE=1.4315m final=2.6844m | ATE(posyaw-aligned) 0.7634+-0.3769m (RMSE 0.8513m)
[comm] /UAV0/UAV1_message (MessageUAV): 10 msgs, total 1983.6 kB, mean 198.36 kB
[comm] /UAV0/request (RequestUAV): 162 msgs, total 332.1 kB, mean 2.05 kB
[comm] /UAV1/UAV0_message (MessageUAV): 3 msgs, total 658.2 kB, mean 219.40 kB
[comm] /UAV1/request (RequestUAV): 249 msgs, total 510.4 kB, mean 2.05 kB
[ctio] RESULT: FAIL
[demo] xVIO (jpl-x/x) rostest: PASS ; collaborative thermal (x_multi_agent): FAIL
[demo] RESULT: FAIL
```

Comparison with Table III of the paper (Mars Yard, ATE mean +- std in m). My numbers come from my own
position+yaw alignment, not from the RPG evaluator, and cover a 23 s window of the truncated bag:

| Agent | Collab. calibrated (paper) | Independent calibrated (paper) | xVIO baseline (paper) | Independent (here) | Collaborative (here) |
|---|---|---|---|---|---|
| UAV0 | 0.1610+-0.0731 | 0.1906+-0.0882 | 0.1835+-0.0926 | 0.45+-0.20 / 0.48+-0.19 (override) / diverged (1 of 3) | diverged (2 of 2 at r=0.1); 0.608+-0.249 (r=0.03) |
| UAV1 | 0.0438+-0.0189 | 0.0621+-0.0248 | 0.0813+-0.0382 | 0.092+-0.031 / 0.111+-0.051 | 0.247+-0.211 / 0.763+-0.377 (r=0.1); crashed after 5 s (r=0.03) |

Communication: RequestUAV = 2.05 kB (paper 2.05 kB) and MessageUAV ~198-220 kB (paper 190.7 kB). 13 MessageUAV
sent in 23 s (2.6 MB in total). The paper's Table IV gives 22.88 kB for its Mars Yard metric; that is defined
differently (an estimated average), so it cannot be compared directly.

## How to reproduce

```
git clone -b osrr-replication https://github.com/OpenSourceRoboticsRepos/jpl-x__x.git
cd jpl-x__x
docker/fetch_data.sh /data/ecervera/replication_scratch/jpl-x__x/data    # then the rosbag reindex line it prints
docker build --progress=plain -t osrr/jpl-x__x:demo .
docker run --rm --cpus=3 --name osrr_xctio -e ROS_DOMAIN_ID=286 \
    -v /data/ecervera/replication_scratch/jpl-x__x/data:/data:ro osrr/jpl-x__x:demo
# parts:  ... osrr/jpl-x__x:demo /docker/run_xvio_test.sh            (~2 min)
#         ... -e MODE=single|collab [-e RATE=0.03] [-e UAV0_OVERRIDE=1] osrr/jpl-x__x:demo /docker/run_ctio_demo.sh
```

Outputs (recorded bags, per-agent CSVs, node logs) go to `/tmp/out` in the container; mount it to keep them.
Build logs: `/data/ecervera/replication_scratch/jpl-x__x/build*.log`; run logs: `final_run.log`, `slow_run.log`.

## Limitations / notes

- This repository on its own is the xVIO baseline only. The paper's collaborative method is released, but in
  `jpl-x/x_multi_agent` and `jpl-x/x_multi_agent_ros`, which the image clones at pinned commits.
- CPU only (the host GPU is down; the method does not use a GPU anyway). The host was heavily loaded (load
  average 7-29). The node is multi-threaded and starts OpenMP threads for photometric calibration, so results are
  timing-dependent and not deterministic. Two agents on 3 CPUs drop filter updates at the README's `-r 0.1`.
  The paper ran each drone in its own Docker container, presumably with more cores.
- Only 23 s of the Mars Yard bag were used (first 1.6 GB of 3.85 GB, under the 2 GB data limit). The README
  window is 41 s.
- The simulated Inveraray visual datasets (Table II) were not run, for lack of time. `inveraray_parallel.bag`
  (1.39 GB) is downloaded in the scratch directory. It needs the commented-out "INVERARAY PARALLEL" initial
  states and the visual vocabulary.
- In the collaborative mode, UAV1's node can abort with `anchor_idx < 0` (thrown in `multi_slam_update.cpp`) when
  it applies a received SLAM-SLAM update. This is an upstream robustness problem, not something I patched.
- The pass criterion of the demo is strict: every agent must cover at least 80 % of the window and have an ATE RMSE below 1 m (`MAX_ATE`), and the
  collaborative run must exchange MessageUAV. With the released parameters it currently prints `RESULT: FAIL`
  because UAV0 diverges in collaborative mode.
