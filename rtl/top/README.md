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

## Filter insert hook

After a reported replacement, the idle controller lends the L1 snoop lookup ports
to the filter for one cycle. Both caches must report the candidate absent.
Simultaneous candidates favor core 0. The filter prioritizes removal when a
miss is selected. Busy cycles drop candidates. A dropped candidate costs an
opportunity to skip a snoop.

Run the regression and the implementation flow from the project root as
described in [the Cadence guide](../../cadence/README.md).