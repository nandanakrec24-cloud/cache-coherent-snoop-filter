# Verification Plan and Status

Every block is tested on its own, then together, then as the full two-core chip under random traffic. All tests below were run with Icarus Verilog 12.0 on commit `9196f19` and pass.

| Level | Testbench | Block(s) under test | Filter sizes | Result |
|---|---|---|---|---|
| Unit | `tb/unit/tb_l1_cache.v` | `l1_cache` | — | PASS |
| Unit | `tb/unit/tb_mesi_controller.v` | `mesi_controller` | — | PASS |
| Unit | `tb/unit/tb_snoop_filter.v` | `snoop_filter` | 0, 4, 16 | PASS |
| Unit | `tb/unit/tb_shared_bus.v` | `shared_bus` | — | PASS |
| Unit | `tb/unit/tb_main_memory_model.v` | `main_memory_model` | — | PASS |
| Integration | `tb/integration/tb_mesi_l1_integration.v` | controller + filter + two L1s | 4 | PASS |
| System | `tb/system/tb_system.v` | `ccms_core` + `main_memory_model` | 0, 4, 16 | PASS |
| Sweep | `scripts/filter_sweep.py` | `tb_system`, 5 workloads × 5 sizes × 5 seeds | 0, 2, 4, 8, 16 | 125 / 125 PASS |

Commands: [unit](../tb/unit/README.md), [integration](../tb/integration/README.md), [system](../tb/system/README.md). `bash cadence/simulate.sh` runs the system test at 0, 4 and 16 entries; `python3 scripts/filter_sweep.py` runs the full sweep.

## Unit tests

### `l1_cache`
18 directed checks: reset, read and write misses (READ, RDX), silent E→M, UPGRADE from S, dirty-victim writeback, snoops on M / absent lines, invalidation during a waiting UPGRADE, core stall during a snoop, delayed `wb_ack`, snoop during writeback, and the eviction report (`evict_valid`) for clean, dirty, empty and surviving-UPGRADE cases. Full list in the [unit README](../tb/unit/README.md).

### `mesi_controller`
- Filter hit on READ skips the snoop; memory supplies the data; the line is granted E.
- Accepted miss removes the address from the filter.
- Memory read request stays valid and stable under backpressure and is accepted exactly once.
- RDX snoops a peer in M, forwards its latest data and grants M.
- READ of a peer in M invalidates it, writes the dirty data once, then fills S.
- Clean peer READ is not invalidated, fills S from memory, and writes nothing.
- Dirty writeback is forwarded and acknowledged only after acceptance.
- A proven-absent insert event is passed through to the filter.

### `snoop_filter`
- Empty filter lookup misses; insert then lookup hits; unrelated address misses.
- Remove makes a stored address miss; duplicate insertion does not duplicate state.
- Fill all entries and exercise round-robin replacement; clear all; reset clears all valid bits.
- `FILTER_ENTRIES=0` always misses and always requires a snoop.

### `shared_bus`
- Reset leaves the bus idle.
- WRITE held under memory backpressure, then accepted.
- READ request acceptance.
- A pending READ blocks a new request.
- READ response forwarded to the controller.
- Next request accepted after the response.

### `main_memory_model`
- Reset and idle; read of initialised contents.
- Write, then read back; a second location.
- Read response arrives later (within 10 cycles) as a one-cycle pulse.
- Reset does not clear memory contents.

## Integration test

`tb_mesi_l1_integration` connects the real controller, filter and two L1s with inline backing memory. It covers clean sharing, UPGRADE with the requester's S copy retained and no memory read, reading a peer's M line with delayed write acceptance, dirty-victim writeback under backpressure while the other core reads that address, simultaneous different-line requests (cache 0 priority), and a filter hit on a known-absent address.

## System test

`tb_system` runs the full `ccms_core` (two L1s, controller, filter with its insertion logic, shared bus) against `main_memory_model`, with two independent random core drivers issuing requests at the same time.

- **Reference model:** every read returns the address's current value.
- **Final sweep:** both cores read every address; each must match the reference.
- **Filter invariant:** every cycle, each valid filter entry is checked against both caches' tag arrays; an entry naming a resident line fails the test.
- **Timeouts:** any request or response stuck for 200 cycles fails the test.

Results at seed 1, 400 accesses per core (`cadence/simulate.sh`):

| Filter entries | Result | Snoops | Skipped | Cycles |
|---:|---|---:|---:|---:|
| 0 | PASS | 620 | 0 | 4,788 |
| 4 | PASS | 549 | 70 | 4,715 |
| 16 | PASS | 470 | 149 | 4,639 |

The sweep's snoop reduction for each workload and size is in [results/sweep/summary.md](../results/sweep/summary.md).

## Coverage notes

- Same-address requests from both cores in adjacent cycles are not a directed test, but they occur constantly in the system test: half the baseline traffic goes to a 4-address set both cores contend for.
- Gate-level (post-synthesis netlist) simulation has not been run; all functional results are RTL.
- Formal verification of the protocol has not been attempted.

## Evidence rule

Record simulator version, command, pass/fail result and commit hash for every reported result. Do not record a test as passing until it has actually run.
