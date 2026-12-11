# Source from the Encounter Digital Implementation console. Each stage saves a GUI-restorable checkpoint.
source [file join [file dirname [info script]] common.tcl]
foreach f [concat $lefs [list $out/ccms_core.v $out/ccms_core.sdc]] {require_file $f}
set init_top_cell ccms_core
set init_verilog $out/ccms_core.v
set init_lef_file $lefs
set init_mmmc_file [file join $root cadence mmmc.tcl]
set init_pwr_net VDD
set init_gnd_net VSS
init_design
floorPlan -site $site -r 1.0 0.55 8 8 8 8
globalNetConnect VDD -type pgpin -pin VDD -inst *
globalNetConnect VSS -type pgpin -pin VSS -inst *
globalNetConnect VDD -type tiehi -inst *
globalNetConnect VSS -type tielo -inst *
addRing -type core_rings -follow core -nets {VDD VSS} \
    -layer [list top $ring_h bottom $ring_h left $ring_v right $ring_v] \
    -width 1.2 -spacing 1.0 -offset 1.0
sroute -connect {corePin} -nets {VDD VSS}
saveDesign $out/floorplan.enc
setPlaceMode -placeIOPins true
placeDesign
optDesign -preCTS
saveDesign $out/placed.enc
set spec $out/clocktree.ctstch
createClockTreeSpec -output $spec -bufferList {CLKBUF_X1 CLKBUF_X2 CLKBUF_X3}
if {[llength [info commands clockDesign]]} {
    clockDesign -specFile $spec -outDir $out/clock_reports
} else {
    specifyClockTree -clkfile $spec
    ckSynthesis -rguide $out/clocktree.rguide
}
optDesign -postCTS -hold
saveDesign $out/cts.enc
setAnalysisMode -analysisType onChipVariation
routeDesign
optDesign -postRoute
optDesign -postRoute -hold
if {[llength $fillers]} {addFiller -cell $fillers -prefix FILL}
globalNetConnect VDD -type pgpin -pin VDD -inst *
globalNetConnect VSS -type pgpin -pin VSS -inst *
saveDesign $out/routed.enc
extractRC
timeDesign -postRoute -outDir $out/setup
timeDesign -postRoute -hold -outDir $out/hold
verifyConnectivity -type all -report $out/connectivity.rpt
verifyGeometry -report $out/drc.rpt
saveNetlist $out/ccms_core_routed.v
defOut $out/ccms_core.def
source [file join $root cadence export.tcl]
