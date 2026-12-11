#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p build/cadence
sources=(tb/system/tb_system.v rtl/top/ccms_core.v rtl/cache/l1_cache.v
         rtl/coherence/{mesi_controller,snoop_filter}.v rtl/interconnect/shared_bus.v
         rtl/memory/main_memory_model.v)
if command -v iverilog >/dev/null && command -v vvp >/dev/null; then
    sim=iverilog
elif command -v irun >/dev/null; then
    sim=irun
elif command -v xrun >/dev/null; then
    sim=xrun
else
    echo "Load Icarus, Incisive (irun) or Xcelium (xrun) and retry." >&2
    exit 1
fi
for n in 0 4 16; do
    image="build/cadence/system$n.vvp"
    logfile="build/cadence/system$n.log"
    if [ "$sim" = iverilog ]; then
        iverilog -g2012 -I rtl/common -s tb_system -P "tb_system.FILTER_ENTRIES=$n" \
            -o "$image" "${sources[@]}"
        vvp "$image" +ops=400 +seed=1 > "$logfile"
    else
        wrapper="build/cadence/test$n.v"
        printf '%s\n' '`timescale 1ns/1ps' \
            "module test$n; tb_system #(.FILTER_ENTRIES($n)) tb(); endmodule" > "$wrapper"
        "$sim" -sv +incdir+rtl/common -top "test$n" "$wrapper" "${sources[@]}" \
            +ops=400 +seed=1 -l "$logfile"
    fi
    grep -E '^(STATS|PASS|FAIL)' "$logfile"
    grep -q '^PASS:' "$logfile"
    if [ "$n" = 0 ]; then
        grep -Eq ' skipped=0 ' "$logfile"
    else
        grep -Eq ' skipped=[1-9][0-9]* ' "$logfile"
    fi
done
