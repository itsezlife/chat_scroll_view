"""One line per run of the veil bench, then the spread of each arm.

    python3 summary.py <label>.log
"""

import json
import sys
from collections import defaultdict

MARK = "VEILBENCH "


lines = [json.loads(it.split(MARK, 1)[1]) for it in open(sys.argv[1]) if MARK in it]
runs = [it for it in lines if "scenario" in it]
if not runs:
    sys.exit("no runs in the log")

head = f"{'scenario':10} {'arm':13} {'#':>2} {'frames':>6} {'sec':>5} {'fps':>6} {'hitch':>5} {'missed':>6} {'b/r/w':>9} {'worst':>6} {'build p50/90/99':>17} {'raster p50/90/99':>19} {'span p50/90/99':>19} rss"
print(f"display {runs[0]['hz']} Hz")
print(head)
three = lambda it: "/".join(f"{it[k]:.1f}" for k in ("p50", "p90", "p99"))
spread = defaultdict(list)
for run in runs:
    causes = run["causes"]
    print(
        f"{run['scenario']:10} {run['arm']:13} {run['round']:>2} {run['frames']:>6} {run['seconds']:>5.1f}"
        f" {run['fps']:>6.1f} {run['hitches']:>5} {run['missed']:>6}"
        f" {causes['build']}/{causes['raster']}/{causes['wait']:<4} {run['worstGapMs']:>6.0f}"
        f" {three(run['build']):>17} {three(run['raster']):>19} {three(run['span']):>19} {run['rssMb']}"
    )
    spread[run["scenario"], run["arm"]].append(run)
print("\nmissed refreshes per second, every run | raster p50, every run | fps")
for (scenario, arm), its in spread.items():
    missed = " ".join(f"{it['missed'] / max(it['seconds'], .001):6.1f}" for it in its)
    raster = " ".join(f"{it['raster']['p50']:5.1f}" for it in its)
    fps = " ".join(f"{it['fps']:5.0f}" for it in its)
    print(f"{scenario:10} {arm:13} {missed} | {raster} | {fps}")

print("\nlate frames by when they were due (ms into the stretch): count, mean begin/build/queue/raster ms")
for scenario, arm in spread:
    slots = defaultdict(list)
    for it in lines:
        if (it.get("of"), it["arm"] if "of" in it else None) != (scenario, arm):
            continue
        late = it["late"]
        slots[late["at"] // 50 * 50 if scenario == "flight" else 0].append(late)
    for at in sorted(slots):
        some = slots[at]
        mean = "/".join(f"{sum(x[k] for x in some) / len(some):.1f}" for k in ("begin", "build", "queue", "raster"))
        print(f"{scenario:10} {arm:13} {at:>4} {len(some):>3}  {mean}")

print("\nimages made")
for it in lines:
    if "images" in it:
        print(f"{it['during']:10} {it['by']:13} {it['images']}")
