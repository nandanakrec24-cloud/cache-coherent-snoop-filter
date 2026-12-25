`timescale 1ns/1ps
// -----------------------------------------------------------------------------
// tb_system : full-system test of ccms_core + main_memory_model
//
// * Two independent core drivers issue random reads and writes at the same
//   time, over a small address pool so the cores share lines, conflict in the
//   direct-mapped caches and force evictions and writebacks.
// * A reference model (ref_mem) records the value of every address. It is
//   updated when a write completes (core_resp_valid). A read passes if it
//   returns the value the address had when the read was accepted or when it
//   completed (a write from the other core can finish in between).
// * At the end, both cores read every address in the pool one at a time and
//   must see exactly the reference value (strict coherence check).
// * Counters report snoops performed and snoops skipped by the filter, for
//   the energy analysis.
//
// Run (from the repo root):
//   iverilog -g2012 -I rtl/common -P tb_system.FILTER_ENTRIES=4 \
//     -o build/tb_system.vvp tb/system/tb_system.v rtl/top/ccms_core.v \
//     rtl/cache/l1_cache.v rtl/coherence/mesi_controller.v \
//     rtl/coherence/snoop_filter.v rtl/interconnect/shared_bus.v \
//     rtl/memory/main_memory_model.v
//   vvp build/tb_system.vvp            (add +vcd to dump build/tb_system.vcd)
// Options: +ops=N (accesses per core, default 400)  +seed=N
// -----------------------------------------------------------------------------
module tb_system;
    parameter FILTER_ENTRIES = 4;
    parameter POOL           = 32;    // default workload: addresses 0..POOL-1 (4 tags x 8 lines)
    parameter REF_DEPTH      = 256;   // reference model covers the whole memory model

    reg clk = 1'b0;
    reg rst_n = 1'b0;
    always #5 clk = ~clk;

    // ---------------- Core-side signals ----------------
    reg         c0_req_valid = 0, c1_req_valid = 0;
    reg         c0_req_write = 0, c1_req_write = 0;
    reg  [15:0] c0_req_addr  = 0, c1_req_addr  = 0;
    reg  [31:0] c0_req_wdata = 0, c1_req_wdata = 0;
    wire        c0_req_ready, c1_req_ready;
    wire        c0_resp_valid, c1_resp_valid;
    wire [31:0] c0_resp_rdata, c1_resp_rdata;

    // ---------------- Memory-side signals ----------------
    wire        mem_req_valid, mem_req_write, mem_req_ready, mem_resp_valid;
    wire [15:0] mem_req_addr;
    wire [31:0] mem_req_wdata, mem_resp_rdata;

    ccms_core #(.FILTER_ENTRIES(FILTER_ENTRIES)) dut (
        .clk(clk), .rst_n(rst_n),
        .core0_req_valid(c0_req_valid), .core0_req_write(c0_req_write),
        .core0_req_addr(c0_req_addr),   .core0_req_wdata(c0_req_wdata),
        .core0_req_ready(c0_req_ready), .core0_resp_valid(c0_resp_valid),
        .core0_resp_rdata(c0_resp_rdata),
        .core1_req_valid(c1_req_valid), .core1_req_write(c1_req_write),
        .core1_req_addr(c1_req_addr),   .core1_req_wdata(c1_req_wdata),
        .core1_req_ready(c1_req_ready), .core1_resp_valid(c1_resp_valid),
        .core1_resp_rdata(c1_resp_rdata),
        .mem_req_valid(mem_req_valid), .mem_req_write(mem_req_write),
        .mem_req_addr(mem_req_addr),   .mem_req_wdata(mem_req_wdata),
        .mem_req_ready(mem_req_ready),
        .mem_resp_valid(mem_resp_valid), .mem_resp_rdata(mem_resp_rdata)
    );

    main_memory_model #(.MEM_DEPTH(256), .READ_LATENCY(2)) u_mem (
        .clk(clk), .rst_n(rst_n),
        .mem_req_valid(mem_req_valid), .mem_req_write(mem_req_write),
        .mem_req_addr(mem_req_addr),   .mem_req_wdata(mem_req_wdata),
        .mem_req_ready(mem_req_ready),
        .mem_resp_valid(mem_resp_valid), .mem_resp_rdata(mem_resp_rdata)
    );

    // ---------------- Reference model ----------------
    reg [31:0] ref_mem [0:REF_DEPTH-1];
    integer errors = 0;
    integer k;
    initial for (k = 0; k < REF_DEPTH; k = k + 1) ref_mem[k] = 32'h0;  // memory model starts at 0

    // Writes update the reference when they complete.
    // (Both cores never complete writes to the same address in one cycle,
    //  because ownership of an address is held by one cache at a time.)
    reg c0_pend_write = 0, c1_pend_write = 0;
    reg [15:0] c0_pend_addr, c1_pend_addr;
    reg [31:0] c0_pend_wdata, c1_pend_wdata, c0_snap, c1_snap;

    always @(posedge clk) begin
        if (c0_resp_valid && c0_pend_write) ref_mem[c0_pend_addr] <= c0_pend_wdata;
        if (c1_resp_valid && c1_pend_write) ref_mem[c1_pend_addr] <= c1_pend_wdata;
    end

    // ---------------- Statistics ----------------
    integer n_reads = 0, n_writes = 0;
    integer n_snoops = 0;            // snoop pulses sent to a peer cache
    integer n_skipped = 0;           // misses whose snoop the filter skipped
    integer n_misses = 0;            // transactions accepted by the controller
    integer n_mem_reads = 0, n_mem_writes = 0;
    integer n_evicts = 0;
    integer n_eligible = 0;          // READ/RDX misses: the ones a filter hit could skip
    integer n_inserts = 0;           // addresses written into the filter

    // Check the defining invariant directly against both cache tag arrays.
    // Sample between active edges after all filter and cache updates settle.
    genvar slot;
    generate for (slot = 0; slot < FILTER_ENTRIES; slot = slot + 1) begin : check_entry
        wire [15:0] addr = dut.u_filter.g_filter.addr_mem[slot];
        wire [2:0] idx = addr[2:0];
        always @(negedge clk) begin
            if (rst_n && dut.u_filter.g_filter.valid_mem[slot]) begin
                if ((dut.u_l1_0.state_mem[idx] != 0 && dut.u_l1_0.tag_mem[idx] == addr[15:3]) ||
                    (dut.u_l1_1.state_mem[idx] != 0 && dut.u_l1_1.tag_mem[idx] == addr[15:3])) begin
                    $display("FAIL: negative filter entry %0d aliases resident address %h", slot, addr);
                    $finish;
                end
            end
        end
    end endgenerate

    always @(posedge clk) if (rst_n) begin
        if (dut.c0_snoop_valid) n_snoops = n_snoops + 1;
        if (dut.c1_snoop_valid) n_snoops = n_snoops + 1;
        if (dut.c0_evict_valid) n_evicts = n_evicts + 1;
        if (dut.c1_evict_valid) n_evicts = n_evicts + 1;
        // The filter gives removal priority, so an insert counts only without one.
        if (dut.known_absent_insert_valid && !dut.filter_remove_valid) n_inserts = n_inserts + 1;
        if (mem_req_valid && mem_req_ready) begin
            if (mem_req_write) n_mem_writes = n_mem_writes + 1;
            else               n_mem_reads  = n_mem_reads  + 1;
        end
        // A miss is accepted in the controller's IDLE state when no
        // writeback is waiting (writebacks have priority).
        if (dut.u_ctrl.state == 4'd0 && dut.u_ctrl.selected_miss &&
            !dut.c0_wb_valid && !dut.c1_wb_valid) begin
            n_misses = n_misses + 1;
            if (dut.u_ctrl.selected_type != 2'b10) n_eligible = n_eligible + 1;
            if (dut.u_ctrl.selected_type != 2'b10 && dut.filter_hit)
                n_skipped = n_skipped + 1;
        end
    end

    // ---------------- Core drivers ----------------
    integer ops = 400;
    integer seed = 1;
    integer TIMEOUT_CYCLES = 200;

    // Random access for core 0. Writes carry {core id, op count} so every
    // written value is unique and traceable in waveforms.
    task core0_access;
        input        write;
        input [15:0] addr;
        input [31:0] wdata;
        output [31:0] rdata;
        integer t;
        begin
            @(negedge clk);
            c0_req_valid = 1; c0_req_write = write; c0_req_addr = addr; c0_req_wdata = wdata;
            t = 0;
            while (!c0_req_ready) begin @(negedge clk); t = t + 1;
                if (t > TIMEOUT_CYCLES) begin $display("FAIL: core0 request stuck addr=%h", addr); $finish; end end
            // accepted on the next rising edge
            c0_pend_write = write; c0_pend_addr = addr; c0_pend_wdata = wdata;
            c0_snap = ref_mem[addr];
            @(negedge clk);
            c0_req_valid = 0;
            t = 0;
            while (!c0_resp_valid) begin @(negedge clk); t = t + 1;
                if (t > TIMEOUT_CYCLES) begin $display("FAIL: core0 response stuck addr=%h", addr); $finish; end end
            rdata = c0_resp_rdata;
            if (!write && rdata !== c0_snap && rdata !== ref_mem[addr]) begin
                $display("FAIL core0 read addr=%h got %h expected %h (or %h) at %0t",
                         addr, rdata, ref_mem[addr], c0_snap, $time);
                errors = errors + 1;
            end
            @(negedge clk);           // let the reference update land
            c0_pend_write = 0;
        end
    endtask

    task core1_access;
        input        write;
        input [15:0] addr;
        input [31:0] wdata;
        output [31:0] rdata;
        integer t;
        begin
            @(negedge clk);
            c1_req_valid = 1; c1_req_write = write; c1_req_addr = addr; c1_req_wdata = wdata;
            t = 0;
            while (!c1_req_ready) begin @(negedge clk); t = t + 1;
                if (t > TIMEOUT_CYCLES) begin $display("FAIL: core1 request stuck addr=%h", addr); $finish; end end
            c1_pend_write = write; c1_pend_addr = addr; c1_pend_wdata = wdata;
            c1_snap = ref_mem[addr];
            @(negedge clk);
            c1_req_valid = 0;
            t = 0;
            while (!c1_resp_valid) begin @(negedge clk); t = t + 1;
                if (t > TIMEOUT_CYCLES) begin $display("FAIL: core1 response stuck addr=%h", addr); $finish; end end
            rdata = c1_resp_rdata;
            if (!write && rdata !== c1_snap && rdata !== ref_mem[addr]) begin
                $display("FAIL core1 read addr=%h got %h expected %h (or %h) at %0t",
                         addr, rdata, ref_mem[addr], c1_snap, $time);
                errors = errors + 1;
            end
            @(negedge clk);
            c1_pend_write = 0;
        end
    endtask

    // ---------------- Workload ----------------
    // Default (no +shared): half the accesses go to a hot set 0..3 that both
    // cores fight over, the rest anywhere in 0..POOL-1. This is the workload
    // behind the published baseline numbers.
    //
    // Mixed workload (+shared=P, +ws=N): P% of accesses go to the shared hot
    // set 0..3; the rest go to the core's PRIVATE working set of N addresses
    // (core 0: 64.., core 1: 128..). With N > 8 lines, private data keeps
    // being evicted and re-fetched: exactly the misses a negative filter can
    // skip, because the other core never holds those addresses.
    integer shared_pct = -1;         // -1 = default workload
    integer ws = 16;

    function [15:0] pick_addr;
        input integer r;
        input integer core;
        begin
            if (shared_pct < 0) begin
                if (r[0]) pick_addr = (r >> 1) % 4;          // hot: 0..3
                else      pick_addr = (r >> 1) % POOL;       // anywhere
            end else if ((r % 100) < shared_pct) begin
                pick_addr = (r / 128) % 4;                   // shared hot set
            end else begin
                pick_addr = (core ? 128 : 64) + (r / 128) % ws;  // private set
            end
        end
    endfunction

    reg [31:0] rd0, rd1;
    integer i0, i1, r0, r1, s0, s1;
    reg done0 = 0, done1 = 0;

    initial begin
        if ($value$plusargs("ops=%d", ops))   ;
        if ($value$plusargs("seed=%d", seed)) ;
        if ($value$plusargs("shared=%d", shared_pct) && shared_pct < 0) begin
            $display("FAIL: +shared must be 0..100");
            $finish;
        end
        if ($value$plusargs("ws=%d", ws)) ;
        if (shared_pct > 100 || ws < 1 || ws > 64) begin
            $display("FAIL: +shared must be 0..100 and +ws 1..64"); $finish;
        end
        if ($test$plusargs("vcd")) begin
            $dumpfile("build/tb_system.vcd");
            $dumpvars(0, tb_system);
        end
        s0 = seed * 7 + 1;
        s1 = seed * 13 + 5;
        $display("tb_system: FILTER_ENTRIES=%0d ops/core=%0d seed=%0d", FILTER_ENTRIES, ops, seed);
        repeat (3) @(negedge clk);
        rst_n = 1;

        fork
            begin : drive0
                for (i0 = 0; i0 < ops; i0 = i0 + 1) begin
                    r0 = $random(s0) & 32'h7fffffff;
                    if (r0 % 10 < 4) begin                       // 40% writes
                        n_writes = n_writes + 1;
                        core0_access(1, pick_addr(r0 >> 4, 0), {16'hC000, i0[15:0]}, rd0);
                    end else begin
                        n_reads = n_reads + 1;
                        core0_access(0, pick_addr(r0 >> 4, 0), 32'h0, rd0);
                    end
                end
                done0 = 1;
            end
            begin : drive1
                for (i1 = 0; i1 < ops; i1 = i1 + 1) begin
                    r1 = $random(s1) & 32'h7fffffff;
                    if (r1 % 10 < 4) begin
                        n_writes = n_writes + 1;
                        core1_access(1, pick_addr(r1 >> 4, 1), {16'hC001, i1[15:0]}, rd1);
                    end else begin
                        n_reads = n_reads + 1;
                        core1_access(0, pick_addr(r1 >> 4, 1), 32'h0, rd1);
                    end
                end
                done1 = 1;
            end
        join

        // Workload-phase counters (before the final sweep adds its own traffic).
        // One line per run, easy to parse for the filter-size sweep.
        $display("RUN filter=%0d shared=%0d ws=%0d seed=%0d ops=%0d misses=%0d eligible=%0d snoops=%0d skipped=%0d inserts=%0d evictions=%0d mem_reads=%0d mem_writes=%0d cycles=%0d",
                 FILTER_ENTRIES, shared_pct, ws, seed, ops, n_misses, n_eligible, n_snoops,
                 n_skipped, n_inserts, n_evicts, n_mem_reads, n_mem_writes, $time/10);

        // ---- Final strict sweep: one access at a time, both cores ----
        // Default workload: addresses 0..POOL-1. Mixed workload: the shared
        // set plus both private working sets.
        for (k = 0; k < REF_DEPTH; k = k + 1) begin
            if ((shared_pct < 0) ? (k < POOL)
                                 : (k < 4 || (k >= 64 && k < 64 + ws) || (k >= 128 && k < 128 + ws))) begin
                core0_access(0, k[15:0], 32'h0, rd0);
                if (rd0 !== ref_mem[k]) begin
                    $display("FAIL final core0 addr=%0d got %h expected %h", k, rd0, ref_mem[k]);
                    errors = errors + 1;
                end
                core1_access(0, k[15:0], 32'h0, rd1);
                if (rd1 !== ref_mem[k]) begin
                    $display("FAIL final core1 addr=%0d got %h expected %h", k, rd1, ref_mem[k]);
                    errors = errors + 1;
                end
            end
        end

        $display("STATS filter=%0d reads=%0d writes=%0d misses=%0d snoops=%0d skipped=%0d mem_reads=%0d mem_writes=%0d evictions=%0d cycles=%0d",
                 FILTER_ENTRIES, n_reads, n_writes, n_misses, n_snoops, n_skipped,
                 n_mem_reads, n_mem_writes, n_evicts, $time/10);
        if (errors == 0) begin
            $display("PASS: system test passed (FILTER_ENTRIES=%0d)", FILTER_ENTRIES);
            $finish;
        end else begin
            $display("FAIL: %0d system check(s) failed", errors);
            $finish;
        end
    end

    initial begin
        #50_000_000;
        $display("FAIL: global timeout");
        $finish;
    end
endmodule
