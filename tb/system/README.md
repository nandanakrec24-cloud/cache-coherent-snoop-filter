# System test (`tb_system.v`)

**Owner:** Nandana

Runs `ccms_core` with `main_memory_model` and two independent random core drivers.

## What it checks
- **Reference model:** every read must return the address's current value (or
  the value it had when the read was accepted, if the other core's write
  completed in between).
- **Final sweep:** both cores read every address one at a time; each must match
  the reference exactly.
- **Timeouts:** any request or response stuck for 200 cycles fails the test.

## Traffic
- 400 accesses per core by default, 40% writes, run at the same time on both cores.
- Addresses 0–31 (4 tags × 8 lines): half go to a hot set 0–3 that both cores
  fight over, so sharing, upgrades, conflicts, evictions and writebacks all occur.

## Statistics printed (for the energy analysis)
`misses`, `snoops` (snoop pulses to a peer), `skipped` (misses whose snoop the
filter skipped), `mem_reads`, `mem_writes`, `evictions`, `cycles`.

## Run (from the repo root)
```sh
mkdir -p build
iverilog -g2012 -I rtl/common -P tb_system.FILTER_ENTRIES=4 \
  -o build/tb_system.vvp tb/system/tb_system.v rtl/top/ccms_core.v \
  rtl/cache/l1_cache.v rtl/coherence/mesi_controller.v \
  rtl/coherence/snoop_filter.v rtl/interconnect/shared_bus.v \
  rtl/memory/main_memory_model.v
vvp build/tb_system.vvp
```
Options: `+ops=N`, `+seed=N`, `+vcd` (writes `build/tb_system.vcd` for power analysis),
`+shared=P` and `+ws=N` (mixed workload, below).

## Workloads
- **Default** (no `+shared`): half the accesses go to a hot set 0–3 both cores
  share, the rest anywhere in 0–31.
- **Mixed** (`+shared=P +ws=N`): P% of accesses go to the shared hot set 0–3;
  the rest go to the core's own private working set of N addresses (core 0 from
  64, core 1 from 128). With N above the 8 cache lines, private data is evicted
  and re-fetched: the misses a negative filter can skip.

## Output lines
- `RUN …`: counters for the workload phase only (before the final sweep):
  misses, `eligible` (READ/RDX misses a filter hit could skip), snoops, skipped,
  `inserts` (addresses written into the filter), evictions, memory traffic, cycles.
  `scripts/filter_sweep.py` parses this line.
- `STATS …`: the same counters including the final sweep (kept for comparison
  with earlier results).
- `PASS` / `FAIL`.
Change `FILTER_ENTRIES` to 0 or 16 for the other sizes.

## Historical baseline before filter integration (seed 1, 400 ops/core)
| Filter entries | Result | Misses | Snoops | Skipped | Mem reads | Mem writes | Evictions | Cycles |
|---:|---|---:|---:|---:|---:|---:|---:|---:|
| 0 | PASS | 620 | 620 | 0 | 470 | 230 | 392 | 4788 |
| 4 | PASS | 620 | 620 | 0 | 470 | 230 | 392 | 4788 |
| 16 | PASS | 620 | 620 | 0 | 470 | 230 | 392 | 4788 |

These results were recorded with the insert hook tied low.

## Current results (insertion enabled, seed 1, 400 ops/core)
| Filter entries | Result | Misses | Snoops | Skipped | Cycles |
|---:|---|---:|---:|---:|---:|
| 0 | PASS | 620 | 620 | 0 | 4788 |
| 4 | PASS | 619 | 549 | 70 | 4715 |
| 16 | PASS | 619 | 470 | 149 | 4639 |

Reproduce with `bash cadence/simulate.sh` from the project root. The full sweep is in `results/sweep/summary.md`.