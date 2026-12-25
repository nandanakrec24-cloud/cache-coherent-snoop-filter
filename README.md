# Cache-coherent snoop filter

A two-core MESI-coherent memory subsystem with private L1 caches and a parameterized negative snoop filter. The filter records addresses known to be absent from both caches so the controller can skip unnecessary peer snoops. The four-entry design was synthesized and routed in Nangate45 using Cadence RTL Compiler and Encounter.

## Simulation

The same seed and 400 accesses per core were used for each configuration. The system test checks returned data against a reference memory and checks each valid filter entry against both caches.

| Filter entries | Accepted misses | Peer snoops | Snoops skipped | Cycles | Result |
|---:|---:|---:|---:|---:|---|
| 0 | 620 | 620 | 0 | 4,788 | Pass |
| 4 | 619 | 549 | 70 | 4,715 | Pass |
| 16 | 619 | 470 | 149 | 4,639 | Pass |

The four-entry filter reduced peer snoops by 11.5% and the sixteen-entry filter by 24.2% on this workload. These numbers include the pending-candidate register added to the filter insertion logic on 17 Dec; the physical implementation below was run on the RTL before that change and must be rerun.

Snoop reduction across filter sizes (0, 2, 4, 8, 16) and five workloads, 5 seeds each: [sweep summary](results/sweep/summary.md) · [per-run data](results/sweep/filter_sweep.csv). Reproduce with `python3 scripts/filter_sweep.py`.

## Pending-register implementation

The [size comparison](results/sweep/energy.md) uses workload-only counters. Run `bash cadence/sweep.sh` after configuring the libraries in the [Cadence guide](cadence/README.md). The batch uses separate directories for each size and a fresh Encounter session for each activity trace. Check the VCD annotation coverage in each power log before using the reported power.

## Historical four-entry physical implementation (before retry logic)

| Metric | Result |
|---|---:|
| Mapped standard cells | 5,533 |
| Target clock | 10 ns (100 MHz) |
| Typical-corner post-route setup worst slack | +6.392 ns |
| Typical-corner post-route hold worst slack | 0.000 ns at report precision |
| Setup / hold violating paths | 0 / 0 |
| Encounter geometry violations | 0 |
| Encounter connectivity problems | 0 |

[Download the historical GDSII layout](results/nangate45/ccms_core.gds) and open the top cell `ccms_core`. Encounter merged the Nangate Open Cell Library cell layouts into this file. Copyright (C) 2004-2011, Nangate Inc. All rights reserved. [Library license](results/nangate45/Nangate-LICENSE.txt). The checked-in DEF contains the placement and routing. Timing uses the project I/O budgets with unspecified external input drivers and output loads. The reported checks cover Encounter geometry and connectivity. Independent LVS, foundry signoff, and post-layout energy measurements remain unverified.

[Cadence run instructions](cadence/README.md) · [Routed DEF and reports](results/nangate45/)
