# Snoop-filter sweep

5 seeds x 1000 accesses per core. Snoop reduction = peer snoops saved versus no filter, same workload and seed. Every run passed the reference-model and filter-invariant checks.

| Workload | 0 entries | 2 entries | 4 entries | 8 entries | 16 entries |
|---|---:|---:|---:|---:|---:|
| baseline | 0.0% | 6.4% | 10.8% | 17.9% | 23.6% |
| shared0 | 0.0% | 12.5% | 22.7% | 42.0% | 47.8% |
| shared10 | 0.0% | 8.8% | 17.2% | 33.1% | 43.3% |
| shared25 | 0.0% | 8.9% | 16.7% | 29.6% | 38.3% |
| shared50 | 0.0% | 7.7% | 13.3% | 22.6% | 31.1% |

Workloads: baseline = original system-test mix (half the accesses to a 4-address set both cores share); sharedP = P% of accesses to that shared set, the rest to each core's private 16-address working set.
