#!/usr/bin/env python3
"""Evaluate a recorded pose estimate against ground truth stored in the same (or another) bag.

GT spec:  tf:<parent>:<child>        (from /tf)
          topic:<name>               (PoseStamped / PoseWithCovarianceStamped / TransformStamped / Odometry)
Prints: number of poses, unaligned position RMSE, final error, and ATE after position+yaw
(4-DoF) alignment as mean +- std (the statistic reported in the paper's tables, RPG evaluator style).
"""
import argparse, math, sys
import numpy as np
import rosbag


def pos_of(msg):
    t = msg._type
    if t.endswith('PoseWithCovarianceStamped') or t.endswith('Odometry'):
        p = msg.pose.pose.position
    elif t.endswith('PoseStamped'):
        p = msg.pose.position
    elif t.endswith('TransformStamped'):
        p = msg.transform.translation
    else:
        raise ValueError(t)
    return [p.x, p.y, p.z]


def load(bags, est_topic, gt):
    est, gtl = [], []
    gt_topic = None
    if gt.startswith('topic:'):
        gt_topic = gt[6:]
    else:
        _, par, chi = gt.split(':')
    for b in bags:
        with rosbag.Bag(b) as bag:
            for topic, msg, t in bag.read_messages():
                if topic == est_topic:
                    est.append([msg.header.stamp.to_sec()] + pos_of(msg))
                elif gt_topic and topic == gt_topic:
                    gtl.append([msg.header.stamp.to_sec()] + pos_of(msg))
                elif not gt_topic and topic in ('/tf', 'tf'):
                    for tr in msg.transforms:
                        if tr.header.frame_id.strip('/') == par and tr.child_frame_id.strip('/') == chi:
                            gtl.append([tr.header.stamp.to_sec()] + pos_of(tr))
    return np.array(est), np.array(gtl)


def associate(est, gt, max_dt=0.05):
    gt = gt[np.argsort(gt[:, 0])]
    out_e, out_g = [], []
    for row in est:
        i = np.searchsorted(gt[:, 0], row[0])
        if i <= 0 or i >= len(gt):
            continue
        t0, t1 = gt[i - 1, 0], gt[i, 0]
        if t1 - t0 > max_dt * 4 or min(row[0] - t0, t1 - row[0]) > max_dt:
            continue
        a = (row[0] - t0) / max(t1 - t0, 1e-9)
        out_e.append(row[1:]); out_g.append((1 - a) * gt[i - 1, 1:] + a * gt[i, 1:])
    return np.array(out_e), np.array(out_g)


def align_posyaw(e, g):
    ce, cg = e.mean(0), g.mean(0)
    E, G = e - ce, g - cg
    th = math.atan2(np.sum(G[:, 1] * E[:, 0] - G[:, 0] * E[:, 1]), np.sum(G[:, 0] * E[:, 0] + G[:, 1] * E[:, 1]))
    R = np.array([[math.cos(th), -math.sin(th), 0], [math.sin(th), math.cos(th), 0], [0, 0, 1]])
    return (R @ E.T).T + cg


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--bag', nargs='+', required=True)
    ap.add_argument('--est', required=True)
    ap.add_argument('--gt', required=True)
    ap.add_argument('--name', default='traj')
    ap.add_argument('--csv', default='')
    ap.add_argument('--min-duration', type=float, default=0.0, help='exit 1 if the estimate covers less than this many seconds')
    ap.add_argument('--max-ate', type=float, default=0.0, help='exit 1 if aligned ATE RMSE exceeds this (0 = no check)')
    a = ap.parse_args()
    est, gt = load(a.bag, a.est, a.gt)
    if len(est) == 0 or len(gt) == 0:
        print(f"[eval] {a.name}: no data (est={len(est)}, gt={len(gt)})")
        sys.exit(1)
    e, g = associate(est, gt)
    if len(e) < 10:
        print(f"[eval] {a.name}: too few associated poses ({len(e)}) est={len(est)} gt={len(gt)}")
        sys.exit(1)
    err = np.linalg.norm(e - g, axis=1)
    ea = align_posyaw(e, g)
    erra = np.linalg.norm(ea - g, axis=1)
    length = np.sum(np.linalg.norm(np.diff(g, axis=0), axis=1))
    dur = est[-1, 0] - est[0, 0]
    print(f"[eval] {a.name}: poses={len(e)} duration={dur:.1f}s gt_path={length:.2f}m "
          f"| unaligned RMSE={np.sqrt(np.mean(err**2)):.4f}m final={err[-1]:.4f}m "
          f"| ATE(posyaw-aligned) {erra.mean():.4f}+-{erra.std():.4f}m (RMSE {np.sqrt(np.mean(erra**2)):.4f}m)")
    if a.csv:
        np.savetxt(a.csv, np.hstack([e, g]), delimiter=',', header='ex,ey,ez,gx,gy,gz')
    rm = np.sqrt(np.mean(erra**2))
    if dur < a.min_duration:
        print(f"[eval] {a.name}: FAIL (estimate covers only {dur:.1f}s < {a.min_duration:.1f}s: node died or stalled)")
        sys.exit(1)
    if not np.isfinite(err).all() or (a.max_ate > 0 and rm > a.max_ate):
        print(f"[eval] {a.name}: FAIL (ATE RMSE {rm:.3f} m > {a.max_ate} m or non-finite)")
        sys.exit(1)
    sys.exit(0)


if __name__ == '__main__':
    main()
