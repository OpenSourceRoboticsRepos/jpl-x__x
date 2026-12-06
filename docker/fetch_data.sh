#!/bin/bash
# Download the demo data into $1 (default ./data). No account needed.
#  - circle_high_vel_restamped.bag : xVIO example bag (xWiki, Google Drive), ~0.99 GB
#  - mars_yard_duo_tf_part.bag     : first 1.6 GB of the 3.9 GB thermal Mars Yard bag (RAL 2022 dataset,
#                                    https://rpg.ifi.uzh.ch/xctio.html); covers t=0..~80 s, the README's
#                                    playback window is -s 9 -u 41. The truncated bag is re-indexed with
#                                    `rosbag reindex` inside the image.
set -e
D=${1:-./data}; mkdir -p "$D"; cd "$D"
[ -s circle_high_vel_restamped.bag ] || curl -L -o circle_high_vel_restamped.bag \
  "https://drive.usercontent.google.com/download?id=1GOKA-OVcAH-L1VUZWAWFs3SIvNbX5CIb&export=download&confirm=t"
if [ ! -s mars_yard_duo_tf.bag ]; then
  [ -s mars_yard_duo_tf_part.bag ] || curl -L -r 0-1599999999 -o mars_yard_duo_tf_part.bag \
    https://download.ifi.uzh.ch/rpg/xCTIO/mars_yard_duo_tf.bag
  echo "Now re-index the truncated bag once:"
  echo "  docker run --rm --cpus=3 -v $PWD:/data osrr/jpl-x__x:demo bash -c 'source /opt/ros/noetic/setup.bash && cd /data && rosbag reindex mars_yard_duo_tf_part.bag && rm -f mars_yard_duo_tf_part.orig.bag'"
fi
