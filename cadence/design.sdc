# Typical Nangate45 Liberty time unit is ns. Confirm the reported clock period.
create_clock -name clk -period 10.0 [get_ports clk]
set_clock_uncertainty 0.20 [get_clocks clk]
# Project assumptions: external data arrives 0..2 ns after the launch edge.
# Reset assertion is asynchronous; model externally timed release for recovery/removal.
set_input_delay -clock clk -max 2.0 [get_ports {core0_req_*valid core0_req_write core0_req_addr* core0_req_wdata* core1_req_*valid core1_req_write core1_req_addr* core1_req_wdata* mem_req_ready mem_resp_valid mem_resp_rdata* rst_n}]
set_input_delay -clock clk -min 0.0 [get_ports {core0_req_*valid core0_req_write core0_req_addr* core0_req_wdata* core1_req_*valid core1_req_write core1_req_addr* core1_req_wdata* mem_req_ready mem_resp_valid mem_resp_rdata* rst_n}]
set_output_delay -clock clk -max 2.0 [all_outputs]
set_output_delay -clock clk -min 0.0 [all_outputs]
