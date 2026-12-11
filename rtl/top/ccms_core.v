`timescale 1ns/1ps
// -----------------------------------------------------------------------------
// ccms_core : synthesizable top of the cache-coherent memory subsystem
//
// Contains:   2 x l1_cache  (one per core)
//             1 x mesi_controller
//             1 x snoop_filter      (size set by FILTER_ENTRIES: 0 = bypass)
//             1 x shared_bus        (controller <-> memory)
//
// Outside:    the two cores and main memory. Main memory is off-chip, so the
//             memory interface leaves this module as top-level pins and the
//             testbench connects main_memory_model to them. This keeps the
//             module synthesizable (no memory model, no initial blocks).
//
// Synthesis:  use ccms_core as the top. Build FILTER_ENTRIES = 0, 4 and 16.
// -----------------------------------------------------------------------------
module ccms_core #(
    parameter ADDR_WIDTH     = 16,
    parameter DATA_WIDTH     = 32,
    parameter FILTER_ENTRIES = 4
) (
    input  wire                  clk,
    input  wire                  rst_n,

    // ---------------- Core 0 ----------------
    input  wire                  core0_req_valid,
    input  wire                  core0_req_write,
    input  wire [ADDR_WIDTH-1:0] core0_req_addr,
    input  wire [DATA_WIDTH-1:0] core0_req_wdata,
    output wire                  core0_req_ready,
    output wire                  core0_resp_valid,
    output wire [DATA_WIDTH-1:0] core0_resp_rdata,

    // ---------------- Core 1 ----------------
    input  wire                  core1_req_valid,
    input  wire                  core1_req_write,
    input  wire [ADDR_WIDTH-1:0] core1_req_addr,
    input  wire [DATA_WIDTH-1:0] core1_req_wdata,
    output wire                  core1_req_ready,
    output wire                  core1_resp_valid,
    output wire [DATA_WIDTH-1:0] core1_resp_rdata,

    // ---------------- Main memory (off-chip) ----------------
    output wire                  mem_req_valid,
    output wire                  mem_req_write,
    output wire [ADDR_WIDTH-1:0] mem_req_addr,
    output wire [DATA_WIDTH-1:0] mem_req_wdata,
    input  wire                  mem_req_ready,
    input  wire                  mem_resp_valid,
    input  wire [DATA_WIDTH-1:0] mem_resp_rdata
);

    // ---------------- L1 <-> controller wires ----------------
    wire                  c0_miss_valid, c1_miss_valid;
    wire [1:0]            c0_miss_type,  c1_miss_type;
    wire [ADDR_WIDTH-1:0] c0_miss_addr,  c1_miss_addr;
    wire                  c0_fill_valid, c1_fill_valid;
    wire [DATA_WIDTH-1:0] c0_fill_data,  c1_fill_data;
    wire [1:0]            c0_fill_state, c1_fill_state;

    wire                  c0_wb_valid, c1_wb_valid;
    wire [ADDR_WIDTH-1:0] c0_wb_addr,  c1_wb_addr;
    wire [DATA_WIDTH-1:0] c0_wb_data,  c1_wb_data;
    wire                  c0_wb_ack,   c1_wb_ack;

    wire                  c0_snoop_valid, c1_snoop_valid;
    wire [ADDR_WIDTH-1:0] c0_snoop_addr,  c1_snoop_addr;
    wire                  c0_snoop_inv,   c1_snoop_inv;
    wire                  c0_snoop_hit,   c1_snoop_hit;
    wire [1:0]            c0_snoop_state, c1_snoop_state;
    wire [DATA_WIDTH-1:0] c0_snoop_data,  c1_snoop_data;

    // Eviction reports from each L1 (pulse + address of the line that left).
    wire                  c0_evict_valid, c1_evict_valid;
    wire [ADDR_WIDTH-1:0] c0_evict_addr,  c1_evict_addr;

    // ---------------- Controller <-> filter wires ----------------
    wire [ADDR_WIDTH-1:0] filter_query_addr;
    wire                  filter_hit;
    wire                  filter_snoop_required;
    wire                  filter_remove_valid;
    wire [ADDR_WIDTH-1:0] filter_remove_addr;
    wire                  filter_insert_absent;
    wire [ADDR_WIDTH-1:0] filter_insert_addr;
    wire                  filter_clear_all;

    // ---------------- Controller <-> bus wires ----------------
    wire                  ctrl_mem_req_valid;
    wire                  ctrl_mem_req_write;
    wire [ADDR_WIDTH-1:0] ctrl_mem_req_addr;
    wire [DATA_WIDTH-1:0] ctrl_mem_req_wdata;
    wire                  ctrl_mem_req_ready;
    wire                  ctrl_mem_resp_valid;
    wire [DATA_WIDTH-1:0] ctrl_mem_resp_rdata;

    // The controller serializes fills. In an idle cycle its snoop read ports
    // are free to check the evicted address in both L1s. A concurrent miss
    // removal takes priority in the filter. Losing a candidate is safe.
    wire ctrl_busy;
    wire [ADDR_WIDTH-1:0] known_absent_insert_addr =
        c0_evict_valid ? c0_evict_addr : c1_evict_addr;
    wire probe_eviction = FILTER_ENTRIES != 0 && !ctrl_busy &&
                          (c0_evict_valid || c1_evict_valid);
    wire known_absent_insert_valid = probe_eviction && !c0_snoop_hit && !c1_snoop_hit;
    // ---------------- L1 cache 0 ----------------
    l1_cache #(.ADDR_WIDTH(ADDR_WIDTH), .DATA_WIDTH(DATA_WIDTH)) u_l1_0 (
        .clk(clk), .rst_n(rst_n),
        .core_req_valid(core0_req_valid), .core_req_write(core0_req_write),
        .core_req_addr(core0_req_addr),   .core_req_wdata(core0_req_wdata),
        .core_req_ready(core0_req_ready), .core_resp_valid(core0_resp_valid),
        .core_resp_rdata(core0_resp_rdata),
        .miss_req_valid(c0_miss_valid), .miss_req_type(c0_miss_type),
        .miss_req_addr(c0_miss_addr),   .fill_valid(c0_fill_valid),
        .fill_data(c0_fill_data),       .fill_state(c0_fill_state),
        .wb_req_valid(c0_wb_valid), .wb_req_addr(c0_wb_addr),
        .wb_req_data(c0_wb_data),   .wb_ack(c0_wb_ack),
        .snoop_valid(c0_snoop_valid), .snoop_addr(probe_eviction ? known_absent_insert_addr : c0_snoop_addr),
        .snoop_invalidate(c0_snoop_inv), .snoop_hit(c0_snoop_hit),
        .snoop_state(c0_snoop_state),    .snoop_data(c0_snoop_data),
        .evict_valid(c0_evict_valid), .evict_addr(c0_evict_addr)
    );

    // ---------------- L1 cache 1 ----------------
    l1_cache #(.ADDR_WIDTH(ADDR_WIDTH), .DATA_WIDTH(DATA_WIDTH)) u_l1_1 (
        .clk(clk), .rst_n(rst_n),
        .core_req_valid(core1_req_valid), .core_req_write(core1_req_write),
        .core_req_addr(core1_req_addr),   .core_req_wdata(core1_req_wdata),
        .core_req_ready(core1_req_ready), .core_resp_valid(core1_resp_valid),
        .core_resp_rdata(core1_resp_rdata),
        .miss_req_valid(c1_miss_valid), .miss_req_type(c1_miss_type),
        .miss_req_addr(c1_miss_addr),   .fill_valid(c1_fill_valid),
        .fill_data(c1_fill_data),       .fill_state(c1_fill_state),
        .wb_req_valid(c1_wb_valid), .wb_req_addr(c1_wb_addr),
        .wb_req_data(c1_wb_data),   .wb_ack(c1_wb_ack),
        .snoop_valid(c1_snoop_valid), .snoop_addr(probe_eviction ? known_absent_insert_addr : c1_snoop_addr),
        .snoop_invalidate(c1_snoop_inv), .snoop_hit(c1_snoop_hit),
        .snoop_state(c1_snoop_state),    .snoop_data(c1_snoop_data),
        .evict_valid(c1_evict_valid), .evict_addr(c1_evict_addr)
    );

    // ---------------- MESI coherence controller ----------------
    mesi_controller #(.ADDR_WIDTH(ADDR_WIDTH), .DATA_WIDTH(DATA_WIDTH)) u_ctrl (
        .clk(clk), .rst_n(rst_n),
        .c0_miss_valid(c0_miss_valid), .c0_miss_type(c0_miss_type), .c0_miss_addr(c0_miss_addr),
        .c0_fill_valid(c0_fill_valid), .c0_fill_data(c0_fill_data), .c0_fill_state(c0_fill_state),
        .c1_miss_valid(c1_miss_valid), .c1_miss_type(c1_miss_type), .c1_miss_addr(c1_miss_addr),
        .c1_fill_valid(c1_fill_valid), .c1_fill_data(c1_fill_data), .c1_fill_state(c1_fill_state),
        .c0_wb_valid(c0_wb_valid), .c0_wb_addr(c0_wb_addr), .c0_wb_data(c0_wb_data), .c0_wb_ack(c0_wb_ack),
        .c1_wb_valid(c1_wb_valid), .c1_wb_addr(c1_wb_addr), .c1_wb_data(c1_wb_data), .c1_wb_ack(c1_wb_ack),
        .c0_snoop_valid(c0_snoop_valid), .c0_snoop_addr(c0_snoop_addr),
        .c0_snoop_invalidate(c0_snoop_inv), .c0_snoop_hit(c0_snoop_hit),
        .c0_snoop_state(c0_snoop_state), .c0_snoop_data(c0_snoop_data),
        .c1_snoop_valid(c1_snoop_valid), .c1_snoop_addr(c1_snoop_addr),
        .c1_snoop_invalidate(c1_snoop_inv), .c1_snoop_hit(c1_snoop_hit),
        .c1_snoop_state(c1_snoop_state), .c1_snoop_data(c1_snoop_data),
        .mem_req_valid(ctrl_mem_req_valid), .mem_req_write(ctrl_mem_req_write),
        .mem_req_addr(ctrl_mem_req_addr),   .mem_req_wdata(ctrl_mem_req_wdata),
        .mem_req_ready(ctrl_mem_req_ready),
        .mem_resp_valid(ctrl_mem_resp_valid), .mem_resp_rdata(ctrl_mem_resp_rdata),
        .filter_query_addr(filter_query_addr), .filter_hit(filter_hit),
        .filter_remove_valid(filter_remove_valid), .filter_remove_addr(filter_remove_addr),
        .known_absent_insert_valid(known_absent_insert_valid),
        .known_absent_insert_addr(known_absent_insert_addr),
        .filter_insert_absent(filter_insert_absent), .filter_insert_addr(filter_insert_addr),
        .filter_clear_all(filter_clear_all),
        .busy(ctrl_busy)
    );

    // ---------------- Snoop filter ----------------
    snoop_filter #(.ADDR_WIDTH(ADDR_WIDTH), .FILTER_ENTRIES(FILTER_ENTRIES)) u_filter (
        .clk(clk), .rst_n(rst_n),
        .query_addr(filter_query_addr),
        .filter_hit(filter_hit),
        .snoop_required(filter_snoop_required),
        .insert_absent(filter_insert_absent),
        .insert_addr(filter_insert_addr),
        .remove_addr_valid(filter_remove_valid),
        .remove_addr(filter_remove_addr),
        .clear_all(filter_clear_all)
    );

    // ---------------- Shared bus: controller <-> off-chip memory ----------------
    shared_bus u_bus (
        .clk(clk), .rst_n(rst_n),
        .ctrl_req_valid(ctrl_mem_req_valid), .ctrl_req_write(ctrl_mem_req_write),
        .ctrl_req_addr(ctrl_mem_req_addr),   .ctrl_req_wdata(ctrl_mem_req_wdata),
        .ctrl_req_ready(ctrl_mem_req_ready),
        .mem_req_valid(mem_req_valid), .mem_req_write(mem_req_write),
        .mem_req_addr(mem_req_addr),   .mem_req_wdata(mem_req_wdata),
        .mem_req_ready(mem_req_ready),
        .mem_resp_valid(mem_resp_valid), .mem_resp_rdata(mem_resp_rdata),
        .ctrl_resp_valid(ctrl_mem_resp_valid), .ctrl_resp_rdata(ctrl_mem_resp_rdata)
    );

endmodule
