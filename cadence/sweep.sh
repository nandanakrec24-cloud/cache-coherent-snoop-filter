#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
root=$PWD
mkdir -p build
if [ "$#" -eq 0 ]; then
    run=$(mktemp -d "$root/build/sweep.XXXXXX")
elif [ "$#" -eq 1 ] && [[ $1 =~ ^sweep\.[[:alnum:]]{6}$ ]] && [ -d "$root/build/$1" ]; then
    run="$root/build/$1"
else
    echo "Usage: bash cadence/sweep.sh [sweep.XXXXXX]" >&2
    exit 2
fi
echo "Results in $run"
exec > >(tee -a "$run/progress.log") 2>&1
out=build/cadence
for tool in rc encounter; do command -v "$tool"; done
for n in 0 4 16; do
    if [ -s "$run/$n/$out/ccms_core.gds" ] &&
       [ -s "$run/$n/$out/routed.enc" ] &&
       grep -q 'Streamout is finished' "$run/$n/route.stdout"; then
        echo "Reusing completed $n-entry layout"
        continue
    fi
    echo "Starting $n entries"
    mkdir -p "$run/$n/build/cadence"
    cd "$run/$n"
    cp -R "$root/rtl" "$root/tb" "$root/cadence" .
    cp -R "$root/lib" .
    # This release of RC can elaborate the top directly with its default parameter.
    for f in rtl/top/ccms_core.v tb/system/tb_system.v; do
        sed -i -r "s/(parameter +FILTER_ENTRIES *= *)4/\\1$n/" "$f"
        grep -E "parameter +FILTER_ENTRIES *= *$n([^0-9]|$)" "$f"
    done
    rc -files cadence/synth.tcl -logfile "$out/rc.log" > rc.stdout 2>&1
    test -s "$out/ccms_core.v"
    test -s "$out/ccms_core.sdc"
    grep -E '^ccms_core |^ +u_filter ' "$out/synth_area.rpt"
    echo 'source cadence/encounter.tcl' > route.tcl
    echo 'exit' >> route.tcl
    encounter -nowin -init route.tcl -log "$out/route.log" > route.stdout 2>&1 || echo "Check $n route.stdout"
    if test -s "$out/ccms_core.gds"; then
        grep -E 'WNS|Violating Paths' "$out"/{setup,hold}/*.summary || true
        tail -n 4 "$out"/{drc,connectivity}.rpt || echo "Check verification reports for $n"
    fi
done

for n in 0 4 16; do
    cd "$run/$n"
    sources=(tb/system/tb_system.v rtl/top/ccms_core.v rtl/cache/l1_cache.v
             rtl/coherence/{mesi_controller,snoop_filter}.v rtl/interconnect/shared_bus.v
             rtl/memory/main_memory_model.v)
    if command -v iverilog >/dev/null && command -v vvp >/dev/null; then
        iverilog -g2012 -I rtl/common -s tb_system -o build/sys.vvp "${sources[@]}"
        simulate=(vvp build/sys.vvp)
    else
        simulate=(irun -sv -access +r +incdir+rtl/common -top tb_system "${sources[@]}")
    fi
    for workload in shared10 baseline; do
        args=(+ops=1000 +seed=1 +vcd)
        if [ "$workload" = shared10 ]; then args+=(+shared=10 +ws=16); fi
        log="$out/$workload.log"
        "${simulate[@]}" "${args[@]}" > "$log" 2>&1
        grep '^PASS:' "$log"
        if grep -q DVEXACC "$log"; then
            echo "Incomplete VCD from Incisive. See $log" >&2
            exit 1
        fi
        grep "^RUN filter=$n " "$log"
        cycles=$(sed -n 's/^RUN .* cycles=\([0-9]*\).*/\1/p' "$log")
        test -n "$cycles"
        # Keep reset and workload exactly as counted by RUN. Exclude the final readback.
        awk -v cycles="$cycles" '
            /\$timescale/ {scale=1}
            scale {unit=unit $0}
            scale && /\$end/ {
                gsub(/[[:space:]]/,"",unit)
                if (unit ~ /timescale1ps\$end/) end=cycles*10000
                else if (unit ~ /timescale1ns\$end/) end=cycles*10
                else exit 2
                scale=0
            }
            /^#[0-9]/ && substr($0,2)+0 > end {found=1; exit}
            {print}
            END {if (!found || !end) exit 3; if (lasttime != end) print "#" end}
            /^#[0-9]/ {lasttime=substr($0,2)+0}
        ' build/tb_system.vcd > "$out/$workload.vcd"
        if test -s "$out/routed.enc"; then
            export WORKLOAD="$workload"
            encounter -nowin -init "$root/cadence/power.tcl" -log "$out/$workload.power.log" > "$workload.stdout" 2>&1 || echo "Check $workload.stdout"
            grep -i 'annotation coverage' "$workload.stdout" || echo "Review activity mapping in $workload.stdout"
        fi
    done
done
echo "Inspect annotation coverage and reports under $run"
