proc run_synthesis {} {
    global root out lib
    set_attribute library $lib /
    set_attribute hdl_search_path [list [file join $root rtl common]] /
    foreach f {cache/l1_cache.v coherence/mesi_controller.v coherence/snoop_filter.v interconnect/shared_bus.v top/ccms_core.v} {
        read_hdl -sv [file join $root rtl $f]
    }
    elaborate ccms_core
    check_design -unresolved > $out/unresolved.rpt
    read_sdc [file join $root cadence design.sdc]
    report timing -lint > $out/constraints.rpt
    synthesize -to_generic -eff medium
    synthesize -to_mapped -eff medium
    report area > $out/synth_area.rpt
    report gates > $out/synth_gates.rpt
    report timing > $out/synth_timing.rpt
    write_hdl -mapped > $out/ccms_core.v
    write_sdc > $out/ccms_core.sdc
}
if {[catch {
    source [file join [file dirname [info script]] common.tcl]
    run_synthesis
} why]} {puts stderr $why; exit 1}
exit
