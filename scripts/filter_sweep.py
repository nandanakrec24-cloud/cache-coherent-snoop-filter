#!/usr/bin/env python3
"""Snoop-filter sweep: how many peer snoops does each filter size save?

Runs tb/system/tb_system.v for every combination of filter size, workload and
seed, checks that every run PASSes, and writes:
  results/sweep/filter_sweep.csv   one row per run
  results/sweep/summary.md         average snoop reduction per size and workload

Run from the repository root (needs Icarus Verilog: iverilog and vvp on PATH):
  python3 scripts/filter_sweep.py
  python3 scripts/filter_sweep.py --sizes 0 4 16 --seeds 3 --ops 1000
"""
import argparse
import csv
import os
import re
import subprocess
import sys

SOURCES = [
    "tb/system/tb_system.v", "rtl/top/ccms_core.v", "rtl/cache/l1_cache.v",
    "rtl/coherence/mesi_controller.v", "rtl/coherence/snoop_filter.v",
    "rtl/interconnect/shared_bus.v", "rtl/memory/main_memory_model.v",
]

# Workloads: name -> plusargs. "baseline" is the original system-test mix
# (half the accesses to a hot set both cores share). The others give each
# core a private working set of 16 addresses (twice the 8-line cache) and
# send the stated percentage of accesses to the shared hot set.
WORKLOADS = {
    "baseline":  [],
    "shared0":   ["+shared=0", "+ws=16"],
    "shared10":  ["+shared=10", "+ws=16"],
    "shared25":  ["+shared=25", "+ws=16"],
    "shared50":  ["+shared=50", "+ws=16"],
}

FIELDS = ["filter", "workload", "seed", "ops", "misses", "eligible", "snoops",
          "skipped", "inserts", "evictions", "mem_reads", "mem_writes", "cycles"]


def run(cmd):
    return subprocess.run(cmd, capture_output=True, text=True)


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--sizes", type=int, nargs="+", default=[0, 2, 4, 8, 16])
    ap.add_argument("--workloads", nargs="+", default=list(WORKLOADS))
    ap.add_argument("--seeds", type=int, default=5, help="seeds 1..N")
    ap.add_argument("--ops", type=int, default=1000, help="accesses per core")
    ap.add_argument("--out", default="results/sweep")
    a = ap.parse_args()

    os.makedirs("build/sweep", exist_ok=True)
    os.makedirs(a.out, exist_ok=True)
    rows, failures = [], []

    for size in a.sizes:
        image = f"build/sweep/system{size}.vvp"
        c = run(["iverilog", "-g2012", "-I", "rtl/common", "-s", "tb_system",
                 "-P", f"tb_system.FILTER_ENTRIES={size}", "-o", image] + SOURCES)
        if c.returncode != 0:
            sys.exit(f"compile failed for FILTER_ENTRIES={size}:\n{c.stderr}")
        for wl in a.workloads:
            for seed in range(1, a.seeds + 1):
                out = run(["vvp", image, f"+ops={a.ops}", f"+seed={seed}"] + WORKLOADS[wl]).stdout
                m = re.search(r"^RUN (.*)$", out, re.M)
                passed = re.search(r"^PASS:", out, re.M) and "FAIL" not in out
                if not (m and passed):
                    failures.append((size, wl, seed))
                    print(f"FAIL size={size} workload={wl} seed={seed}")
                    print("\n".join(l for l in out.splitlines() if "FAIL" in l)[:400])
                    continue
                kv = dict(x.split("=") for x in m.group(1).split())
                row = {"filter": size, "workload": wl, "seed": seed}
                row.update({k: int(kv[k]) for k in FIELDS[3:]})
                rows.append(row)
            print(f"size {size:>2}  {wl:<9} done")

    with open(os.path.join(a.out, "filter_sweep.csv"), "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=FIELDS)
        w.writeheader()
        w.writerows(rows)

    # Summary: snoop reduction = snoops saved relative to the same workload
    # and seed with no filter (size 0), averaged over seeds.
    base = {(r["workload"], r["seed"]): r for r in rows if r["filter"] == 0}
    lines = ["# Snoop-filter sweep", "",
             f"{a.seeds} seeds x {a.ops} accesses per core. Snoop reduction = peer snoops saved "
             "versus no filter, same workload and seed. Every run passed the reference-model "
             "and filter-invariant checks." if not failures else
             f"WARNING: {len(failures)} run(s) failed; see console output.", "",
             "| Workload | " + " | ".join(f"{s} entries" for s in a.sizes) + " |",
             "|---|" + "---:|" * len(a.sizes)]
    for wl in a.workloads:
        cells = []
        for s in a.sizes:
            rs = [r for r in rows if r["filter"] == s and r["workload"] == wl]
            pairs = [(r, base.get((wl, r["seed"]))) for r in rs]
            pairs = [(r, b) for r, b in pairs if b and b["snoops"]]
            if not pairs:
                cells.append("n/a")
                continue
            red = sum(1 - r["snoops"] / b["snoops"] for r, b in pairs) / len(pairs)
            cells.append(f"{100 * red:.1f}%")
        lines.append(f"| {wl} | " + " | ".join(cells) + " |")
    lines += ["", "Workloads: baseline = original system-test mix (half the accesses to a 4-address "
              "set both cores share); sharedP = P% of accesses to that shared set, the rest to "
              "each core's private 16-address working set."]
    with open(os.path.join(a.out, "summary.md"), "w") as f:
        f.write("\n".join(lines) + "\n")
    print("\n".join(lines))
    sys.exit(1 if failures else 0)


if __name__ == "__main__":
    main()
