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

## Filter insert hook (open)
Both L1s' eviction reports are wired up as `c0_evict_*` / `c1_evict_*`.
`known_absent_insert_valid` is tied to 0 until the insert logic is added, so the
filter never skips a snoop yet. The system is still fully coherent.

Rule for the insert logic: insert an address only if it left one cache, the
other cache does not hold it, and no fill or ownership grant for it is pending.

## Status
- Compiles cleanly with Icarus Verilog; passes `tb/system/tb_system.v` at 0, 4, 16 entries.
- Yosys generic synthesis: 0 problems, no latches.
  Generic cell counts: 8,900 (0 entries), 9,618 (4), 11,236 (16). These are
  technology-independent counts, not SKY130/Cadence area.
