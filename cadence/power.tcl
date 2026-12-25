# Start a fresh process per workload to avoid mixing activity annotations.
if {[catch {
    source build/cadence/routed.enc
    setAnalysisMode -analysisType onChipVariation
    extractRC
    set prefix [file normalize [file join build cadence $env(WORKLOAD)]]
    read_activity_file -format VCD -scope tb_system/dut -report_missing_nets true $prefix.vcd
    report_power -outfile $prefix.power.rpt
} reason]} {
    puts stderr $reason
    exit 1
}
exit
