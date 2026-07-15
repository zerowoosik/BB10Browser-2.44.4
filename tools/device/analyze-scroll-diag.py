#!/usr/bin/env python3
"""Stratified scroll-regression analysis for BB10Browser44 diagnostic logs.

Why stratification is mandatory (2026-07-15 lesson): progressive first-paint
exposes the page from FCP, so scroll samples now include the hydration window
where paint is legitimately ~2x slower. Comparing mixed samples against a
pre-progressive log (all samples post-load) manufactured a phantom engine
regression. Verified result of the first stratified run:

    b35 loaded  paint med/p95 = 20/30   b50 loaded  paint med/p95 = 20/35   -> no engine regression
    b35 loaded  swap  p95/max = 18/19   b50 loaded  swap  p95/max = 28/63   -> swap tail IS real (fence/drain 0/0)
    b50 loading paint med/p95 = 32/69                                       -> what users actually feel

Inputs (same monotonic clock across all files):
  --timing  startup-timing log  (NAV_START / NAV_LOAD_FINISHED anchors, t_ms=)
  --stderr  web stderr log      ([WEBKIT] bb10 compositor-direct-slow at_ms=... lines)
  --debug   app debug log       ([<ms>] APP ... lines; optional, cover-hide anchor)
  --touch   touch log           ([<ms>] TOUCH ... lines; optional, gesture windows +
                                 touch->next-slow-frame latency join)

Only frames >= the engine's slow threshold (20ms) appear in stderr, so all
figures are TAIL statistics, not full-frame FPS.

Release gate usage (build workflow §15): run the standard gesture protocol,
then compare the "loaded" stratum against the last-good table above. A new
BAR fails the gate if loaded paint p95 or swap p95 worsens by >30%.
"""
import argparse
import re
import statistics
import sys


def parse_timing(path):
    """Collect every [NAV_START, NAV_LOAD_FINISHED] window by generation.

    A session may navigate several times; anchoring on the first start and
    the last finish once misclassified two minutes of post-load browsing as
    "loading" (2026-07-16). Loading = inside any per-generation window.
    """
    starts, ends = {}, {}
    for line in open(path, encoding="utf-8", errors="replace"):
        m = re.search(r"t_ms=(\d+) .*event=NAV_START generation=(\d+)", line)
        if m:
            starts.setdefault(int(m.group(2)), int(m.group(1)))
        m = re.search(r"t_ms=(\d+) .*event=NAV_LOAD_FINISHED generation=(\d+)", line)
        if m:
            ends[int(m.group(2))] = int(m.group(1))
    windows = [(starts[g], ends[g]) for g in sorted(starts) if g in ends]
    return windows


def parse_slow(path):
    rows = []
    pat = re.compile(
        r"compositor-direct-slow at_ms=(\d+) total_ms=(\d+) setup_ms=(\d+) "
        r"apply_ms=(\d+) paint_ms=(\d+) swap_ms=(\d+) did_ms=(\d+)")
    for line in open(path, encoding="utf-8", errors="replace"):
        m = pat.search(line)
        if m:
            rows.append(tuple(int(x) for x in m.groups()))
    return rows


def parse_prefixed_ts(path, needle):
    out = []
    for line in open(path, encoding="utf-8", errors="replace"):
        if needle in line:
            m = re.match(r"\[(\d+)\]", line)
            if m:
                out.append(int(m.group(1)))
    return out


def pstats(values):
    if not values:
        return "n=0"
    s = sorted(values)
    n = len(s)
    p95 = s[min(n - 1, int(round(0.95 * (n - 1))))]
    return (f"n={n} med={statistics.median(s):.0f} "
            f"p95={p95} max={s[-1]}")


def report(name, rows):
    total = [r[1] for r in rows]
    paint = [r[4] for r in rows]
    swap = [r[5] for r in rows]
    print(f"  {name:26s} total[{pstats(total)}]")
    print(f"  {'':26s} paint[{pstats(paint)}] swap[{pstats(swap)}]")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--timing", required=True)
    ap.add_argument("--stderr", required=True)
    ap.add_argument("--debug")
    ap.add_argument("--touch")
    args = ap.parse_args()

    windows = parse_timing(args.timing)
    if not windows:
        sys.exit("timing log has no completed NAV windows - cannot stratify")
    rows = parse_slow(args.stderr)
    if not rows:
        sys.exit("stderr log has no compositor-direct-slow lines "
                 "(diagnostic-trace off, or no slow frames)")

    def in_loading(t):
        return any(a <= t <= b for a, b in windows)

    loading = [r for r in rows if in_loading(r[0])]
    loaded = [r for r in rows if not in_loading(r[0])]
    print(f"nav windows: {[(b - a) for a, b in windows]} ms x{len(windows)}")
    print("== slow frames (>=20ms) stratified ==")
    report("loading(<load-finished)", loading)
    report("loaded(>=load-finished)", loaded)
    report("all(mixed - do not gate)", rows)

    if args.touch:
        # Approximate input->present tail: for each touch MOVE, the delay to
        # the next slow-frame completion. Only slow frames are logged, so
        # this is the tail of the latency distribution, not its center.
        moves = parse_prefixed_ts(args.touch, "MTOUCH_MOVE")
        frame_ts = sorted(r[0] for r in rows)
        joins = []
        fi = 0
        for t in sorted(moves):
            while fi < len(frame_ts) and frame_ts[fi] < t:
                fi += 1
            if fi < len(frame_ts) and frame_ts[fi] - t <= 200:
                joins.append(frame_ts[fi] - t)
        print("== touch MOVE -> next slow-frame end (tail join, <=200ms) ==")
        print(f"  {pstats(joins)}")


if __name__ == "__main__":
    main()
