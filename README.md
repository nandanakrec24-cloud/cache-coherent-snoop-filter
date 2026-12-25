# Cache-coherent snoop filter

A two-core MESI-coherent memory subsystem with private L1 caches and a parameterized negative snoop filter. The filter records addresses known to be absent from both caches so the controller can skip unnecessary peer snoops. The 0-, 4- and 16-entry configurations were synthesized and routed in Nangate45 using Cadence RTL Compiler and Encounter.

## Simulation

The same seed and 400 accesses per core were used for each configuration. The system test checks returned data against a reference memory and checks each valid filter entry against both caches.

| Filter entries | Accepted misses | Peer snoops | Snoops skipped | Cycles | Result |
|---:|---:|---:|---:|---:|---|
| 0 | 620 | 620 | 0 | 4,788 | Pass |
| 4 | 619 | 549 | 70 | 4,715 | Pass |
| 16 | 619 | 470 | 149 | 4,639 | Pass |

The four-entry filter reduced peer snoops by 11.5% and the sixteen-entry filter by 24.2% on this workload.
Snoop reduction across filter sizes (0, 2, 4, 8, 16) and five workloads, 5 seeds each: [sweep summary](results/sweep/summary.md) · [per-run data](results/sweep/filter_sweep.csv). Reproduce with `python3 scripts/filter_sweep.py`.

## Workload energy at 100 MHz

Bypass had the lowest estimated energy among the three sizes on both workloads. With 10% shared traffic, the 16-entry design reduced peer snoops by 43.5% and increased estimated workload energy by 25.04%. Encounter directly matched 5.40–6.15% of design objects to RTL VCD activity and propagated activity through the design. Treat the ranking as an estimate for these runs.

| Entries | Cell area (µm²) | u_filter share | Average power (mW) | Cycles | Snoops | Skipped | Energy (nJ) | Energy vs 0 |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 0 | 11,476 | 0% | 1.411788 | 10,864 | 1,163 | 0 | 153.38 | 0% |
| 4 | 13,231 | 8.90% | 1.632998 | 10,655 | 953 | 210 | 174.00 | +13.44% |
| 16 | 15,720 | 23.34% | 1.847812 | 10,379 | 657 | 504 | 191.78 | +25.04% |

[Baseline, power breakdown and six reports](results/sweep/energy.md) · [Run the sweep](cadence/sweep.sh)

## Nangate45 post-route results

All three designs met the 10 ns target at the typical corner. Encounter reported zero setup and hold violations, zero geometry violations and clean connectivity for each size. Hold slack is shown at report precision.

| Entries and reports | Mapped cells | Cell area (µm²) | Filter cells | Filter area (µm²) | Filter share | Setup WNS (ns) | Hold WNS (ns) |
|---|---:|---:|---:|---:|---:|---:|---:|
| [0](results/sweep/physical/0/) | 4,840 | 11,476 | 0 | 0 | 0% | +6.335 | 0.000 |
| [4](results/sweep/physical/4/) | 5,565 | 13,231 | 501 | 1,178 | 8.90% | +6.355 | 0.000 |
| [16](results/sweep/physical/16/) | 6,541 | 15,720 | 1,483 | 3,669 | 23.34% | +6.313 | 0.000 |

Filter share uses the mapped cell area of u_filter divided by the total mapped cell area. The retry register is in the top level. [Six workload runs, 1,000 operations per core](results/nangate45/simulation.txt)

[Download the four-entry GDSII layout](results/nangate45/ccms_core.gds) and open the top cell `ccms_core`. Encounter merged the Nangate Open Cell Library cell layouts into this file. Copyright (C) 2004-2011, Nangate Inc. All rights reserved. [Library license](results/nangate45/Nangate-LICENSE.txt). The checked-in DEF contains the placement and routing. Timing uses the project I/O budgets with unspecified external input drivers and output loads. The reported checks cover Encounter geometry and connectivity. Independent LVS and foundry signoff remain unverified.

[Cadence run instructions](cadence/README.md) · [Routed DEF and reports](results/nangate45/)
