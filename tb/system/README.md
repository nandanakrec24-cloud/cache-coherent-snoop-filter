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
Options: `+ops=N`, `+seed=N`, `+vcd` (writes `build/tb_system.vcd` for power analysis).
Change `FILTER_ENTRIES` to 0 or 16 for the other sizes.

## Results (seed 1, 400 ops/core)
| Filter entries | Result | Misses | Snoops | Skipped | Mem reads | Mem writes | Evictions | Cycles |
|---:|---|---:|---:|---:|---:|---:|---:|---:|
| 0 | PASS | 620 | 620 | 0 | 470 | 230 | 392 | 4788 |
| 4 | PASS | 620 | 620 | 0 | 470 | 230 | 392 | 4788 |
| 16 | PASS | 620 | 620 | 0 | 470 | 230 | 392 | 4788 |

`skipped` is 0 at every size because no inserts happen yet (see `rtl/top/README.md`).
Once the insert logic is added, `skipped` should rise with filter size.

Also passed with seeds 2–11 at 1,000 ops/core. A deliberately broken L1 (ignoring
invalidations) is caught within the first ~100 cycles.
