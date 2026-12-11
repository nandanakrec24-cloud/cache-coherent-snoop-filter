set root [file normalize [file join [file dirname [info script]] ..]]
source [file join $root cadence kit.tcl]
set out [file join $root build cadence]
file mkdir $out
proc require_file {path} {
    if {![file isfile $path] || ![file readable $path] || [file size $path] == 0} {
        error "Missing or empty file: $path. Check cadence/kit.tcl or the preceding stage."
    }
}
require_file $lib
