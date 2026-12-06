# x library (jpl-x/x) + the paper's collaborative thermal-inertial odometry
# (jpl-x/x_multi_agent + jpl-x/x_multi_agent_ros), ROS 1 Noetic, CPU only.
#
# Two independent catkin workspaces are built in this image:
#   /ws_x   : THIS repo (x, xVIO library, Nov 2020) + jpl-x/x_vio_ros (ROS wrapper)
#             -> single-agent xVIO, rostest `utest_node` on the xVIO example bag
#   /ws_ma  : jpl-x/x_multi_agent (installed in /opt/x, PHOTOMETRIC_CALI=MULTI_UAV=REQUEST_COMM=ON)
#             + jpl-x/x_multi_agent_ros -> the RAL 2022 collaborative method (CTIO)
#
# Build:
#   docker build --progress=plain -t osrr/jpl-x__x:demo .
#
# Data (not in the image, mount at /data):
#   circle_high_vel_restamped.bag  (xVIO example, Google Drive id 1GOKA-OVcAH-L1VUZWAWFs3SIvNbX5CIb, 0.99 GB)
#   mars_yard_duo_tf*.bag          (https://download.ifi.uzh.ch/rpg/xCTIO/mars_yard_duo_tf.bag, 3.9 GB;
#                                   the first 1.6 GB + `rosbag reindex` is enough, see docker/fetch_data.sh)
#
# Run (both demos, prints "[demo] RESULT: PASS|FAIL"):
#   docker run --rm --cpus=3 --name osrr_xctio -e ROS_DOMAIN_ID=286 \
#       -v /path/to/data:/data osrr/jpl-x__x:demo
#   docker run ... osrr/jpl-x__x:demo /docker/run_xvio_test.sh     # xVIO (this repo) rostest only
#   docker run ... osrr/jpl-x__x:demo /docker/run_ctio_demo.sh     # collaborative thermal demo only
#     env: UAV0_OVERRIDE=1 (UAV0 with UAV1 tracker params, docker/uav0_alt.yaml), MAX_ATE (1.0 m), RATE (bag rate, default 0.1), START (s, 9), DURATION (s, 23 = what the 1.6 GB partial bag covers), MODE (both/single/collab), CTIO_BAG
FROM ros:noetic-perception-focal

ENV DEBIAN_FRONTEND=noninteractive
SHELL ["/bin/bash", "-c"]

RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential cmake git wget ca-certificates g++-10 gcc-10 \
        python3-catkin-tools python3-numpy python3-scipy \
        libeigen3-dev libgoogle-glog-dev libgflags-dev libatlas-base-dev libsuitesparse-dev \
        libboost-all-dev \
        ros-noetic-cv-bridge ros-noetic-image-geometry ros-noetic-image-transport \
        ros-noetic-dynamic-reconfigure ros-noetic-tf ros-noetic-rostest ros-noetic-rosbag \
        ros-noetic-cmake-modules \
    && rm -rf /var/lib/apt/lists/*

ARG JOBS=3

# ---------- Ceres 2.0.0 and NLopt 2.7.1 (focal ships 1.14 / 2.6.1; x_multi_agent requires >=) ----------
RUN cd /tmp && git clone -q --depth 1 -b 2.0.0 https://github.com/ceres-solver/ceres-solver.git \
    && cmake -S ceres-solver -B ceres-build -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF \
         -DBUILD_EXAMPLES=OFF -DBUILD_BENCHMARKS=OFF \
    && cmake --build ceres-build -j${JOBS} && cmake --install ceres-build \
    && git clone -q --depth 1 -b v2.7.1 https://github.com/stevengj/nlopt.git \
    && cmake -S nlopt -B nlopt-build -DCMAKE_BUILD_TYPE=Release -DNLOPT_PYTHON=OFF -DNLOPT_OCTAVE=OFF \
         -DNLOPT_MATLAB=OFF -DNLOPT_GUILE=OFF -DNLOPT_SWIG=OFF -DNLOPT_TESTS=OFF \
    && cmake --build nlopt-build -j${JOBS} && cmake --install nlopt-build \
    && rm -rf /tmp/* && ldconfig

# ---------- 1) this repo (x / xVIO) + x_vio_ros ----------
ARG X_VIO_ROS_COMMIT=620b790
COPY CMakeLists.txt package.xml LICENSE README.md /ws_x/src/x/
COPY include /ws_x/src/x/include
COPY src /ws_x/src/x/src
RUN git clone -q https://github.com/jpl-x/x_vio_ros.git /ws_x/src/x_vio_ros \
    && cd /ws_x/src/x_vio_ros && git checkout -q ${X_VIO_ROS_COMMIT} \
    && source /opt/ros/noetic/setup.bash && cd /ws_x \
    && catkin config --extend /opt/ros/noetic -DCMAKE_BUILD_TYPE=Release \
    && catkin build -j${JOBS} --no-status x_vio_ros \
    && catkin build -j${JOBS} --no-status x_vio_ros --no-deps --make-args tests

# ---------- 2) x_multi_agent (collaborative library) -> /opt/x ----------
ARG XMA_COMMIT=672f5bb
ARG XMA_ROS_COMMIT=a1a3cbd
RUN git clone -q https://github.com/jpl-x/x_multi_agent.git /src/x_multi_agent \
    && cd /src/x_multi_agent && git checkout -q ${XMA_COMMIT} \
    && CC=gcc-10 CXX=g++-10 cmake -S . -B build -DCMAKE_BUILD_TYPE=Release \
         -DPHOTOMETRIC_CALI=ON -DMULTI_UAV=ON -DREQUEST_COMM=ON \
    && cmake --build build -j${JOBS} && cmake --install build && ldconfig

# ---------- 3) x_multi_agent_ros ----------
# its CMakeLists hard-codes NLopt_DIR / Ceres_DIR to the author's home: make those prefixes
# symlinks to /usr/local (whole prefix, so the exported targets' relative paths resolve)
RUN mkdir -p /home/viciopoli/InstalledLibs \
    && ln -s /usr/local /home/viciopoli/InstalledLibs/nlopt \
    && ln -s /usr/local /home/viciopoli/InstalledLibs/Ceres \
    && git clone -q https://github.com/jpl-x/x_multi_agent_ros.git /ws_ma/src/x_multi_agent_ros \
    && cd /ws_ma/src/x_multi_agent_ros && git checkout -q ${XMA_ROS_COMMIT} \
    && source /opt/ros/noetic/setup.bash && cd /ws_ma \
    && catkin config --extend /opt/ros/noetic -DCMAKE_BUILD_TYPE=Release \
         -DCMAKE_C_COMPILER=gcc-10 -DCMAKE_CXX_COMPILER=g++-10 -Dx_DIR=/opt/x/lib/cmake/x \
         -DPHOTOMETRIC_CALI=ON -DMULTI_UAV=ON -DREQUEST_COMM=ON \
    && catkin build -j${JOBS} --no-status x_vio_ros

COPY docker /docker
RUN chmod +x /docker/*.sh
ENV ROS_MASTER_URI=http://localhost:11586
CMD ["/docker/run_demo.sh"]
