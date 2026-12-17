# Top level (`ccms_core.v`)

**Owner:** Nandana

Synthesizable top of the subsystem. This is the module to use as the top for
synthesis and layout.

| Inside `ccms_core` | Outside (testbench) |
|---|---|
| 2 × `l1_cache`, `mesi_controller`, `snoop_filter`, `shared_bus` | The two cores, `main_memory_model` (off-chip) |

## Ports
- `core0_req_*` / `core0_resp_*` and `core1_req_*` / `core1_resp_*`: same handshake as `l1_cache`.
- `mem_req_*` / `mem_resp_*`: the shared bus's memory side; connect `main_memory_model` here.

## Parameters
| Parameter | Default | Note |
|---|---:|---|
| `ADDR_WIDTH` | 16 | `shared_bus` is fixed at 16/32 |
| `DATA_WIDTH` | 32 | |
| `FILTER_ENTRIES` | 4 | Build 0 (bypass), 4 and 16 for the energy sweep |

## Filter insertion

Each L1 reports evicted addresses (`evict_valid` / `evict_addr`). An evicted
address is inserted into the negative filter only in a cycle where:

1. the controller is idle (no fill or ownership grant in flight),
2. no miss is being accepted (the filter would give that removal priority), and
3. a probe of **both** L1s, through their snoop lookup ports, finds it absent.

The controller drives no snoop in such a cycle, so the lookup ports are free to
borrow. A candidate that cannot be probed at once (usually because the evicting
cache's own refill is accepted in that same cycle) waits in a one-entry pending
register and is retried on the next free cycle; a newer eviction replaces an
older waiting one. Dropping a candidate only loses an opportunity, never
correctness. With FILTER_ENTRIES = 0 nothing is probed or held.

The pending register raised the snoops skipped on the seed-1 system test from
36 to 70 (4 entries) and from 53 to 149 (16 entries). See
`results/sweep/summary.md` for the full sweep.

Run the regression and the implementation flow from the project root as
described in [the Cadence guide](../../cadence/README.md).