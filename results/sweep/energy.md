# Post-route workload energy

**Bypass had the lowest estimated energy on both workloads.** Neither tested filter size reached energy break-even. The estimates cover the routed ccms_core including both L1s, the controller and shared bus. External memory and processor cores are outside the power boundary.

## 10% shared traffic

| Entries | Cell area (µm²) | u_filter share | Average power (mW) | Cycles | Snoops | Skipped | Energy (nJ) | Energy vs 0 |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 0 | 11,476 | 0% | 1.411788 | 10,864 | 1,163 | 0 | 153.38 | 0% |
| 4 | 13,231 | 8.90% | 1.632998 | 10,655 | 953 | 210 | 174.00 | +13.44% |
| 16 | 15,720 | 23.34% | 1.847812 | 10,379 | 657 | 504 | 191.78 | +25.04% |

At 16 entries, the controller sent 506 fewer snoops than bypass. Of these, 504 were filter skips and two were due to fewer accepted misses. The 4.46% cycle reduction coincided with a 30.88% increase in average power. For energy break-even, power could rise by only 4.67% at that cycle count. The four-entry design had a 1.96% power budget increase at break-even and used 15.67% more power.

## Baseline mix

| Entries | Cell area (µm²) | u_filter share | Average power (mW) | Cycles | Snoops | Skipped | Energy (nJ) | Energy vs 0 |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 0 | 11,476 | 0% | 1.433358 | 10,324 | 1,378 | 0 | 147.98 | 0% |
| 4 | 13,231 | 8.90% | 1.653098 | 10,162 | 1,217 | 159 | 167.99 | +13.52% |
| 16 | 15,720 | 23.34% | 1.863594 | 10,005 | 1,052 | 324 | 186.45 | +26.00% |

## Power breakdown

All powers are in mW. Each row links to its Encounter report.

| Workload / entries | Internal | Switching | Leakage | Direct VCD coverage |
|---|---:|---:|---:|---:|
| [10% / 0](physical/0/shared10.power.rpt) | 0.702652 | 0.311133 | 0.398003 | 5.62% |
| [10% / 4](physical/4/shared10.power.rpt) | 0.796910 | 0.355530 | 0.480557 | 6.15% |
| [10% / 16](physical/16/shared10.power.rpt) | 0.892798 | 0.404750 | 0.550264 | 5.40% |
| [Baseline / 0](physical/0/baseline.power.rpt) | 0.716918 | 0.318555 | 0.397885 | 5.62% |
| [Baseline / 4](physical/4/baseline.power.rpt) | 0.810974 | 0.361543 | 0.480581 | 6.15% |
| [Baseline / 16](physical/16/baseline.power.rpt) | 0.905512 | 0.407390 | 0.550691 | 5.40% |

## Method and limits

Incisive ran 1,000 operations per core with seed 1. The mixed workload used +shared=10 +ws=16. The baseline omitted +shared. Each VCD covered time zero through the RUN timestamp, including reset and excluding the final readback. All six simulations passed. [Counters](../nangate45/simulation.txt)

Encounter 13.10 restored each routed checkpoint, extracted RC and read the RTL VCD at tb_system/dut for the typical 1.1 V view. Direct annotation covered 5.40–6.15% of design objects. Encounter propagated activity and reported zero instances without activity. The low direct coverage limits confidence in the absolute power and relative ranking. A routed gate-level activity trace would provide a stronger cross-check.

Energy (nJ) = total average power (mW) × RUN cycles × 0.01 at 10 ns per cycle. Percent changes use unrounded energy relative to bypass for the same workload. The area share counts only the u_filter hierarchy. Candidate selection and retry storage sit in the top level. These results cover three sizes and one seed per workload.
