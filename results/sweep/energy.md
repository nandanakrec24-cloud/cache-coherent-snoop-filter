# Energy comparison for the pending-register RTL

The counts below come from the [committed sweep](filter_sweep.csv), seed 1, 1,000 operations per core, 10% shared traffic and 16 private addresses per core. The RUN interval includes reset and ends before the final readback. The six Incisive RUN records match these counters. Dashes mark pending activity-based power and energy results.

| Entries | Cell area (µm²) | u_filter share | Average power (mW) | Cycles | Snoops | Skipped | Energy (nJ) | Energy vs 0 |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 0 | 11,476 | 0% | — | 10,864 | 1,163 | 0 | — | — |
| 4 | 13,231 | 8.90% | — | 10,655 | 953 | 210 | — | — |
| 16 | 15,720 | 23.34% | — | 10,379 | 657 | 504 | — | — |

At 10 ns per cycle, energy in nJ equals average power in mW × cycles × 0.01. At equal energy, average power can rise by 1.96% for four entries or 4.67% for sixteen entries relative to bypass. The lowest-energy size depends on measured power. The pending register and candidate selection are outside u_filter, so its hierarchy share excludes some filter overhead.

For the baseline mix, the corresponding (cycles, snoops, skipped) counts are (10,324, 1,378, 0), (10,162, 1,217, 159) and (10,005, 1,052, 324). Use the matching simulator's RUN line for each measured VCD if the Cadence stimulus differs.

The [bypass reports](physical/0/) show 4,840 mapped cells and no u_filter instance. Post-route setup and hold worst slacks were +6.335 ns and 0.000 ns at report precision, with zero violating paths. Encounter reported clean geometry and connectivity.
