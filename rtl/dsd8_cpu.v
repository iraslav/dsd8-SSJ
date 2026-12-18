// dsd8_cpu.v -- DSD-8 core and its frozen conformance interface

module dsd8_cpu (
    input  wire        clk,
    input  wire        rst_n,
    output wire [8:0]  imem_addr,
    input  wire [15:0] imem_data,
    output wire [7:0]  io_port,
    output wire [7:0]  io_wdata,
    input  wire [7:0]  io_rdata,
    output wire        io_rd,
    output wire        io_wr,
    input  wire        io_ready,
    output wire        halted,
    output wire        retire,
    output wire [8:0]  retire_pc,
    output wire [15:0] retire_ir,
    output wire        retire_rf_we,
    output wire [2:0]  retire_rf_addr,
    output wire [7:0]  retire_rf_data,
    output wire        retire_mem_we,
    output wire [7:0]  retire_mem_addr,
    output wire [7:0]  retire_mem_data,
    output wire [3:0]  retire_flags
);

    wire debug_halted_unused;
    wire [8:0] debug_pc_unused;
    wire [15:0] debug_ir_unused;
    wire [3:0] debug_flags_unused;
    wire [7:0] debug_reg_data_unused;
    wire [31:0] debug_trace_data_unused;
    wire debug_break_ack_unused;

    dsd8_cpu_impl core (
        .clk                (clk),
        .rst_n              (rst_n),
        .imem_addr          (imem_addr),
        .imem_data          (imem_data),
        .io_port            (io_port),
        .io_wdata           (io_wdata),
        .io_rdata           (io_rdata),
        .io_rd              (io_rd),
        .io_wr              (io_wr),
        .io_ready           (io_ready),
        .halted             (halted),
        .retire             (retire),
        .retire_pc          (retire_pc),
        .retire_ir          (retire_ir),
        .retire_rf_we       (retire_rf_we),
        .retire_rf_addr     (retire_rf_addr),
        .retire_rf_data     (retire_rf_data),
        .retire_mem_we      (retire_mem_we),
        .retire_mem_addr    (retire_mem_addr),
        .retire_mem_data    (retire_mem_data),
        .retire_flags       (retire_flags),
        .debug_halt_request (1'b0),
        .debug_step_request (1'b0),
        .debug_run_request  (1'b0),
        .debug_break_enable (1'b0),
        .debug_break_addr   (9'h000),
        .debug_break_update_toggle (1'b0),
        .debug_tap_reset_toggle (1'b0),
        .debug_reg_addr     (3'h0),
        .debug_trace_index  (3'h0),
        .debug_break_ack_toggle (debug_break_ack_unused),
        .debug_halted       (debug_halted_unused),
        .debug_pc           (debug_pc_unused),
        .debug_ir           (debug_ir_unused),
        .debug_flags        (debug_flags_unused),
        .debug_reg_data     (debug_reg_data_unused),
        .debug_trace_data   (debug_trace_data_unused)
    );

    /* verilator lint_off UNUSEDSIGNAL */
    wire unused_debug = debug_halted_unused ^ ^debug_pc_unused ^
                        ^debug_ir_unused ^ ^debug_flags_unused ^
                        ^debug_reg_data_unused ^ ^debug_trace_data_unused ^
                        debug_break_ack_unused;
    /* verilator lint_on UNUSEDSIGNAL */

endmodule
