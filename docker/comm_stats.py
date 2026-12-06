#!/usr/bin/env python3
"""Count inter-UAV messages (RequestUAV / MessageUAV) and their serialized size in a recorded bag."""
import sys, collections, rosbag
cnt, size = collections.Counter(), collections.Counter()
with rosbag.Bag(sys.argv[1]) as bag:
    for topic, raw, t in bag.read_messages(raw=True):
        typ = raw[0]
        if 'RequestUAV' in typ or 'MessageUAV' in typ:
            cnt[(topic, typ.split('/')[-1])] += 1
            size[(topic, typ.split('/')[-1])] += len(raw[1])
if not cnt:
    print('[comm] no inter-UAV messages recorded')
for k in sorted(cnt):
    print(f'[comm] {k[0]} ({k[1]}): {cnt[k]} msgs, total {size[k]/1024:.1f} kB, mean {size[k]/cnt[k]/1024:.2f} kB')
