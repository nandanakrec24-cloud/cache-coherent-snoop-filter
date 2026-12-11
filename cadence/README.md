# Reproduce the four-entry implementation

Run the commands from the repository root in a Linux shell with the lab's Cadence environment loaded. The recorded run used Incisive 10.20, Encounter RTL Compiler 12.10 and Encounter Digital Implementation 13.10.

1. Place the NangateOpenCellLibrary typical Liberty file at `lib/NangateOpenCellLibrary_typical.lib`. Place `rtk-tech.lef`, `stdcells.lef`, `stdcells.gds`, `rtk-stream-out.map` and `rtk-typical.captable` in `lib/mflowgen-freepdk45/`, or edit the paths in `cadence/kit.tcl`. [Physical kit revision used](https://github.com/mflowgen/freepdk-45nm/tree/d3be42a72ca6eabff54a4f3be50c16613f69f1b6)
2. Run the simulation and synthesis in the shell.

   ```bash
   bash cadence/simulate.sh
   rc -files cadence/synth.tcl -logfile build/cadence/rc.log
   ```

3. Launch `encounter -log build/cadence/encounter.log`. At its Tcl prompt run `source cadence/encounter.tcl`.
4. Review `build/cadence/setup/`, `hold/` (under the same directory), `drc.rpt`, and `connectivity.rpt`. The routed checkpoint, DEF, and merged `ccms_core.gds` are also in `build/cadence/`.
