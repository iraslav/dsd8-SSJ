`timescale 1ns/1ps

module tb_debug_tap;
    reg tck;
    reg rst_n;
    reg tms;
    reg tdi;
    wire tdo;
    wire halt_request;
    wire step_request;
    wire run_request;
    wire break_enable;
    wire [8:0] break_addr;
    wire [2:0] reg_addr;
    wire [2:0] trace_index;
    wire break_update_toggle;
    wire tap_reset_toggle;
    reg break_ack_toggle;
    reg debug_halted;
    reg [8:0] debug_pc;
    reg [15:0] debug_ir;
    reg [3:0] debug_flags;
    reg [7:0] debug_reg_data;
    reg [31:0] debug_trace_data;
    integer errors;
    reg [31:0] scan_result;
    reg [1023:0] vcd_path;

    initial begin
        if ($value$plusargs("VCD=%s", vcd_path)) begin
            $dumpfile(vcd_path);
            $dumpvars(0, tb_debug_tap);
        end
    end

    dsd8_debug_tap dut (
        .tck(tck), .rst_n(rst_n), .tms(tms), .tdi(tdi), .tdo(tdo),
        .debug_halt_request(halt_request),
        .debug_step_request(step_request),
        .debug_run_request(run_request),
        .debug_break_enable(break_enable),
        .debug_break_addr(break_addr),
        .debug_reg_addr(reg_addr),
        .debug_trace_index(trace_index),
        .debug_break_update_toggle(break_update_toggle),
        .debug_tap_reset_toggle(tap_reset_toggle),
        .debug_break_ack_toggle(break_ack_toggle),
        .debug_halted(debug_halted),
        .debug_pc(debug_pc),
        .debug_ir(debug_ir),
        .debug_flags(debug_flags),
        .debug_reg_data(debug_reg_data),
        .debug_trace_data(debug_trace_data)
    );

    task tap_cycle;
        input tms_value;
        input tdi_value;
        begin
            tms = tms_value;
            tdi = tdi_value;
            #5 tck = 1'b1;
            #5 tck = 1'b0;
        end
    endtask

    task select_instruction;
        input [3:0] instruction;
        integer i;
        begin
            tap_cycle(1'b1, 1'b0);
            tap_cycle(1'b1, 1'b0);
            tap_cycle(1'b0, 1'b0);
            tap_cycle(1'b0, 1'b0);
            for (i = 0; i < 4; i = i + 1)
                tap_cycle(i == 3, instruction[i]);
            tap_cycle(1'b1, 1'b0);
            tap_cycle(1'b0, 1'b0);
        end
    endtask

    task scan_data;
        input [31:0] data_in;
        output [31:0] data_out;
        integer i;
        begin
            data_out = 32'h0000_0000;
            tap_cycle(1'b1, 1'b0);
            tap_cycle(1'b0, 1'b0);
            tap_cycle(1'b0, 1'b0);
            for (i = 0; i < 32; i = i + 1) begin
                data_out[i] = tdo;
                tap_cycle(i == 31, data_in[i]);
            end
            tap_cycle(1'b1, 1'b0);
            tap_cycle(1'b0, 1'b0);
        end
    endtask

    initial begin
        tck = 1'b0;
        rst_n = 1'b0;
        tms = 1'b1;
        tdi = 1'b0;
        debug_halted = 1'b1;
        debug_pc = 9'h12A;
        debug_ir = 16'h4ABC;
        debug_flags = 4'hD;
        debug_reg_data = 8'h5A;
        debug_trace_data = 32'h0123_4567;
        break_ack_toggle = 1'b0;
        errors = 0;
        scan_result = 0;

        repeat (2) tap_cycle(1'b1, 1'b0);
        rst_n = 1'b1;
        if (dut.current_ir !== 4'h1 || halt_request !== 1'b0 ||
            step_request !== 1'b0 || run_request !== 1'b0 ||
            break_enable !== 1'b0 || break_addr !== 9'h000 ||
            reg_addr !== 3'h0 || trace_index !== 3'h0) begin
            $display("external reset defaults mismatch");
            errors = errors + 1;
        end
        repeat (5) tap_cycle(1'b1, 1'b0);
        tap_cycle(1'b0, 1'b0);

        select_instruction(4'h1);
        scan_data(32'h0000_0000, scan_result);
        if (scan_result !== 32'h4453_4438) begin
            $display("IDCODE mismatch: got %08x", scan_result);
            errors = errors + 1;
        end

        select_instruction(4'h2);
        scan_data(32'h0000_194D, scan_result);
        if (halt_request !== 1'b1 || break_enable !== 1'b1 ||
            break_addr !== 9'h129 || reg_addr !== 3'h1 ||
            trace_index !== 3'h0) begin
            $display("CONTROL update mismatch");
            errors = errors + 1;
        end
        // Attempt a second breakpoint payload before acknowledging the first.
        // The TAP must reject the early update and keep the original bundle.
        scan_data(32'h0000_0A0C, scan_result);
        if (break_enable !== 1'b1 || break_addr !== 9'h129 ||
            reg_addr !== 3'h0 || trace_index !== 3'h0) begin
            $display("pending breakpoint update was not rejected");
            errors = errors + 1;
        end
        break_ack_toggle = break_update_toggle;

        scan_data(32'h0000_194E, scan_result);
        if (halt_request !== 1'b0 || step_request !== 1'b1 ||
            run_request !== 1'b0) begin
            $display("STEP command mismatch");
            errors = errors + 1;
        end

        scan_data(32'h0000_194F, scan_result);
        if (halt_request !== 1'b0 || step_request !== 1'b1 ||
            run_request !== 1'b1) begin
            $display("RUN command mismatch");
            errors = errors + 1;
        end

        select_instruction(4'h3);
        scan_data(32'h0000_0000, scan_result);
        if (scan_result !== {2'b00, 1'b1, 4'hD, 9'h12A, 16'h4ABC}) begin
            $display("STATUS mismatch: got %08x", scan_result);
            errors = errors + 1;
        end

        select_instruction(4'h4);
        scan_data(32'h0000_0000, scan_result);
        if (scan_result !== 32'h0000_005A) begin
            $display("REG_READ mismatch: got %08x", scan_result);
            errors = errors + 1;
        end

        select_instruction(4'h5);
        scan_data(32'h0000_0000, scan_result);
        if (scan_result !== 32'h0123_4567) begin
            $display("TRACE_READ mismatch: got %08x", scan_result);
            errors = errors + 1;
        end

        // Reset after a non-default instruction, command updates, and an
        // already-shifted DR must restore the complete TAP/debug state.
        repeat (5) tap_cycle(1'b1, 1'b0);
        tap_cycle(1'b0, 1'b0);
        if (dut.current_ir !== 4'h1 || halt_request !== 1'b0 ||
            step_request !== 1'b0 || run_request !== 1'b0 ||
            break_enable !== 1'b0 || break_addr !== 9'h000 ||
            reg_addr !== 3'h0 || trace_index !== 3'h0) begin
            $display("TMS TAP reset defaults mismatch");
            errors = errors + 1;
        end

        // The default instruction is immediately usable after reset.
        scan_data(32'h0000_0000, scan_result);
        if (scan_result !== 32'h4453_4438) begin
            $display("post-reset IDCODE mismatch: got %08x", scan_result);
            errors = errors + 1;
        end

        // Subsequent IR/DR operation must still work after the TMS reset.
        break_ack_toggle = break_update_toggle;
        repeat (3) tap_cycle(1'b0, 1'b0);
        select_instruction(4'h2);
        scan_data(32'h0000_0A0C, scan_result);
        break_ack_toggle = break_update_toggle;
        if (break_enable !== 1'b1 || break_addr !== 9'h141 ||
            reg_addr !== 3'h0 || trace_index !== 3'h0) begin
            $display("post-reset CONTROL update mismatch");
            errors = errors + 1;
        end

        if (errors == 0) $display("TESTBENCH: PASS");
        else $display("TESTBENCH: FAIL (%0d errors)", errors);
        $finish;
    end
endmodule
