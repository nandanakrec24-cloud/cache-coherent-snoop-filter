source [file join [file dirname [info script]] common.tcl]
create_library_set -name typ_lib -timing [list $lib]
if {$cap_table eq {}} {
    create_rc_corner -name typ_rc -T 25
} else {
    require_file $cap_table
    create_rc_corner -name typ_rc -T 25 -cap_table $cap_table
}
create_delay_corner -name typ_delay -library_set typ_lib -rc_corner typ_rc
# RC excludes a physical-only tap master absent from this Nangate LEF kit.
# Drop only that redundant exclusion while preserving the synthesis handoff.
set in_sdc [open $out/ccms_core.sdc r]
set layout_sdc [read $in_sdc]
close $in_sdc
set tap_exclusion {set_dont_use [get_lib_cells NangateOpenCellLibrary/TAPCELL_X1]}
set physical_sdc [open $out/ccms_core_layout.sdc w]
foreach line [split $layout_sdc "\n"] {
    if {[string trim $line] ne $tap_exclusion} {puts $physical_sdc $line}
}
close $physical_sdc
create_constraint_mode -name functional -sdc_files [list $out/ccms_core_layout.sdc]
create_analysis_view -name typical -constraint_mode functional -delay_corner typ_delay
set_analysis_view -setup {typical} -hold {typical}
