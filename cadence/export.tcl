# May also be sourced after restoring routed.enc in a fresh Innovus session.
source [file join [file dirname [info script]] common.tcl]
foreach f [concat $cell_gds [list $stream_map]] {require_file $f}
if {![llength $cell_gds]} {error "Set cell_gds in cadence/kit.tcl"}
streamOut $out/ccms_core.gds -mapFile $stream_map -merge $cell_gds -structureName ccms_core -units 10000 -mode ALL
require_file $out/ccms_core.gds
