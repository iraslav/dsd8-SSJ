`timescale 1ns/1ps

// Exercise the actual debug CPU breakpoint CDC with unrelated clocks.  The
// request source models the TCK-domain TAP contract: it holds the bundled
// enable/address fields until the CPU-domain acknowledgement matches the
// request toggle.
module tb_debug_breakpoint_cdc;
    reg clk;
    reg tck;
    reg rst_n;
    wire [8:0] imem_addr;
    reg [15:0] imem_data;
    wire [7:0] io_port;
    wire [7:0] io_wdata;
    wire io_rd;
    wire io_wr;
    wire halted;
    wire retire;
    wire [8:0] retire_pc;
    wire [15:0] retire_ir;
    wire retire_rf_we;
    wire [2:0] retire_rf_addr;
    wire [7:0] retire_rf_data;
    wire retire_mem_we;
    wire [7:0] retire_mem_addr;
    wire [7:0] retire_mem_data;
    wire [3:0] retire_flags;
    reg debug_halt_request;
    reg debug_step_request;
    reg debug_run_request;
    reg debug_break_enable;
    reg [8:0] debug_break_addr;
    reg debug_break_update_toggle;
    reg debug_tap_reset_toggle;
    reg [2:0] debug_reg_addr;
    reg [2:0] debug_trace_index;
    wire debug_break_ack_toggle;
    wire debug_halted;
    wire [8:0] debug_pc;
    wire [15:0] debug_ir;
    wire [3:0] debug_flags;
    wire [7:0] debug_reg_data;
    wire [31:0] debug_trace_data;
    integer errors;
    integer n;
    reg [1023:0] vcd_path;

    initial begin
        if ($value$plusargs("VCD=%s", vcd_path)) begin
            $dumpfile(vcd_path);
            $dumpvars(0, tb_debug_breakpoint_cdc);
        end
    end

    always #5 clk = ~clk;       // 100 MHz CPU clock
    always #7 tck = ~tck;       // unrelated ~71 MHz TCK, different phase

    // An all-NOP image lets the PC traverse every address without introducing
    // an architectural halt before the breakpoint under test.
    always @* imem_data = 16'h0000;

    dsd8_cpu_impl dut (
        .clk(clk), .rst_n(rst_n), .imem_addr(imem_addr), .imem_data(imem_data),
        .io_port(io_port), .io_wdata(io_wdata), .io_rdata(8'h00),
        .io_rd(io_rd), .io_wr(io_wr), .io_ready(1'b1), .halted(halted),
        .retire(retire), .retire_pc(retire_pc), .retire_ir(retire_ir),
        .retire_rf_we(retire_rf_we), .retire_rf_addr(retire_rf_addr),
        .retire_rf_data(retire_rf_data), .retire_mem_we(retire_mem_we),
        .retire_mem_addr(retire_mem_addr), .retire_mem_data(retire_mem_data),
        .retire_flags(retire_flags),
        .debug_halt_request(debug_halt_request),
        .debug_step_request(debug_step_request),
        .debug_run_request(debug_run_request),
        .debug_break_enable(debug_break_enable),
        .debug_break_addr(debug_break_addr),
        .debug_break_update_toggle(debug_break_update_toggle),
        .debug_tap_reset_toggle(debug_tap_reset_toggle),
        .debug_reg_addr(debug_reg_addr),
        .debug_trace_index(debug_trace_index),
        .debug_break_ack_toggle(debug_break_ack_toggle),
        .debug_halted(debug_halted), .debug_pc(debug_pc), .debug_ir(debug_ir),
        .debug_flags(debug_flags), .debug_reg_data(debug_reg_data),
        .debug_trace_data(debug_trace_data)
    );

    task wait_for_break_ack;
        integer limit;
        begin
            limit = 0;
            while (debug_break_ack_toggle !== debug_break_update_toggle &&
                   limit < 20) begin
                @(posedge clk);
                #1;
                limit = limit + 1;
            end
            if (debug_break_ack_toggle !== debug_break_update_toggle) begin
                $display("breakpoint CDC acknowledgement timeout");
                errors = errors + 1;
            end
        end
    endtask

    task wait_for_breakpoint;
        input [8:0] expected_pc;
        input integer limit;
        integer cycles;
        begin
            cycles = 0;
            while (!debug_halted && cycles < limit) begin
                @(posedge clk);
                #1;
                cycles = cycles + 1;
            end
            if (!debug_halted || debug_pc !== expected_pc) begin
                $display("breakpoint mismatch: halted=%b pc=%03h expected=%03h",
                         debug_halted, debug_pc, expected_pc);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        clk = 1'b0;
        tck = 1'b0;
        rst_n = 1'b0;
        debug_halt_request = 1'b0;
        debug_step_request = 1'b0;
        debug_run_request = 1'b0;
        debug_break_enable = 1'b0;
        debug_break_addr = 9'h000;
        debug_break_update_toggle = 1'b0;
        debug_tap_reset_toggle = 1'b0;
        debug_reg_addr = 3'h0;
        debug_trace_index = 3'h0;
        errors = 0;

        #31 rst_n = 1'b1;

        // Running update: several address bits change together. The active
        // destination bundle must not expose an intermediate address.
        debug_break_enable = 1'b1;
        debug_break_addr = 9'h155;
        debug_break_update_toggle = ~debug_break_update_toggle;
        @(posedge clk);
        #1;
        if (dut.debug_break_addr_active !== 9'h000) begin
            $display("breakpoint became active before request synchronization");
            errors = errors + 1;
        end
        wait_for_break_ack;
        if (dut.debug_break_addr_active !== 9'h155 ||
            dut.debug_break_enable_active !== 1'b1) begin
            $display("coherent running breakpoint capture mismatch: addr=%03h en=%b",
                     dut.debug_break_addr_active, dut.debug_break_enable_active);
            errors = errors + 1;
        end
        wait_for_breakpoint(9'h155, 420);

        // Halted update: move the breakpoint to a different multi-bit pattern
        // while stopped, then resume and verify the new address is used.
        debug_break_addr = 9'h00A;
        debug_break_update_toggle = ~debug_break_update_toggle;
        wait_for_break_ack;
        debug_run_request = ~debug_run_request;
        n = 0;
        while (debug_halted && n < 20) begin
            @(posedge clk);
            #1;
            n = n + 1;
        end
        wait_for_breakpoint(9'h00A, 420);

        // Disable while halted, resume, then update again while the CPU is
        // running. No old/intermediate address may stop the processor.
        debug_break_enable = 1'b0;
        debug_break_update_toggle = ~debug_break_update_toggle;
        wait_for_break_ack;
        debug_run_request = ~debug_run_request;
        repeat (20) @(posedge clk);
        if (debug_halted) begin
            $display("CPU remained halted after breakpoint disable");
            errors = errors + 1;
        end
        debug_break_enable = 1'b1;
        debug_break_addr = 9'h1A5;
        debug_break_update_toggle = ~debug_break_update_toggle;
        wait_for_break_ack;
        wait_for_breakpoint(9'h1A5, 420);

        // A TAP reset event must dominate a request that is still in flight;
        // the CPU must not capture the stale 0x1FF bundle after reset.
        debug_break_enable = 1'b1;
        debug_break_addr = 9'h1FF;
        debug_break_update_toggle = ~debug_break_update_toggle;
        debug_tap_reset_toggle = ~debug_tap_reset_toggle;
        debug_break_enable = 1'b0;
        debug_break_addr = 9'h000;
        repeat (6) @(posedge clk);
        if (dut.debug_break_enable_active !== 1'b0 ||
            dut.debug_break_addr_active !== 9'h000) begin
            $display("TAP reset did not clear outstanding breakpoint bundle");
            errors = errors + 1;
        end

        // Reset during an outstanding transfer. Both domains return to toggle
        // zero, so the next request must still be accepted normally.
        debug_break_enable = 1'b1;
        debug_break_addr = 9'h1FF;
        debug_break_update_toggle = ~debug_break_update_toggle;
        #2 rst_n = 1'b0;
        repeat (4) @(posedge clk);
        debug_break_enable = 1'b0;
        debug_break_addr = 9'h000;
        debug_break_update_toggle = 1'b0;
        @(negedge clk);
        rst_n = 1'b1;
        repeat (4) @(posedge clk);
        if (debug_break_ack_toggle !== 1'b0 || debug_halted) begin
            $display("reset during outstanding transfer did not recover: ack=%b halted=%b pc=%03h",
                     debug_break_ack_toggle, debug_halted, debug_pc);
            errors = errors + 1;
        end

        debug_break_enable = 1'b1;
        debug_break_addr = 9'h020;
        debug_break_update_toggle = 1'b1;
        wait_for_break_ack;
        wait_for_breakpoint(9'h020, 40);

        if (errors == 0) $display("TESTBENCH: PASS");
        else $display("TESTBENCH: FAIL (%0d errors)", errors);
        $finish;
    end
endmodule
