# shared helpers: ROS 1 master on a non-default port (11300 + ROS_DOMAIN_ID)
export ROS_DOMAIN_ID=${ROS_DOMAIN_ID:-286}
export ROS_PORT=$((11300 + ROS_DOMAIN_ID))
export ROS_MASTER_URI=http://localhost:${ROS_PORT}
export ROS_HOME=/tmp/ros_home; mkdir -p $ROS_HOME
start_master() {
  roscore -p ${ROS_PORT} > /tmp/roscore.log 2>&1 &
  ROSCORE_PID=$!
  for i in $(seq 1 30); do rosparam list >/dev/null 2>&1 && return 0; sleep 1; done
  echo "[demo] roscore did not start"; return 1
}
stop_master() { kill -INT ${ROSCORE_PID} 2>/dev/null; sleep 2; pkill -f rosmaster 2>/dev/null; true; }
