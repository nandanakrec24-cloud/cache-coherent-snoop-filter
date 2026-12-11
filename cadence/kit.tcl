# Set absolute paths from your Linux VM. Tcl braces support spaces in names.
set lib [file join $root lib NangateOpenCellLibrary_typical.lib]
# Technology first, then cell abstracts. For a combined LEF, give one file.
set physical [file join $root lib mflowgen-freepdk45]
set lefs [list [file join $physical rtk-tech.lef] [file join $physical stdcells.lef]]
set cell_gds [list [file join $physical stdcells.gds]]
set stream_map [file join $physical rtk-stream-out.map]
# Optional matching Innovus cap table. Empty uses the tech LEF for estimated RC.
set cap_table [file join $physical rtk-typical.captable]
set site FreePDK45_38x28_10R_NP_162NW_34O
set ring_h metal5
set ring_v metal6
set fillers {FILLCELL_X32 FILLCELL_X16 FILLCELL_X8 FILLCELL_X4 FILLCELL_X2 FILLCELL_X1}
