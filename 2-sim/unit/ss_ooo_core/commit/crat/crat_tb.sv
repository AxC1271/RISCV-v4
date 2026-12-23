`timescale 1ns / 1ps

module crat_tb();

    logic clk, rst_n;
    logic [4:0] rd_a, rd_b;
    logic [1:0] we;
    logic [5:0] new_rd_preg_a, new_rd_preg_b;
    logic [31:0][5:0] crat_out;

    int errors = 0;

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    crat dut (
        .clk(clk),
        .rst_n(rst_n),
        .rd_a(rd_a),
        .rd_b(rd_b),
        .we(we),
        .new_rd_preg_a(new_rd_preg_a),
        .new_rd_preg_b(new_rd_preg_b),
        .crat_out(crat_out)
    );

    task automatic check_reg(input logic [4:0] arch_reg, input logic [5:0] exp_preg, input string label);
        if (crat_out[arch_reg] !== exp_preg) begin
            $display("[FAIL] %s: x%0d expected p%0d, got p%0d", label, arch_reg, exp_preg, crat_out[arch_reg]);
            errors++;
        end
    endtask

    initial begin
        // default inputs
        rst_n         = 1'b0;
        we            = 2'b00;
        rd_a          = 5'd0;
        rd_b          = 5'd0;
        new_rd_preg_a = 6'd0;
        new_rd_preg_b = 6'd0;

        // 1. reset test: identity mapping
        repeat (2) @(posedge clk);
        #1;
        for (int i = 0; i < 32; i++) begin
            check_reg(i[4:0], i[5:0], "reset_identity");
        end
        rst_n = 1'b1;

        // 2. single-lane a write: x1 -> p32
        @(negedge clk);
        we            = 2'b01;
        rd_a          = 5'd1;
        new_rd_preg_a = 6'd32;
        @(posedge clk); #1;
        check_reg(5'd1, 6'd32, "lane_a_write");

        // 3. dual-lane distinct writes: x2 -> p33, x3 -> p34
        @(negedge clk);
        we            = 2'b11;
        rd_a          = 5'd2;
        new_rd_preg_a = 6'd33;
        rd_b          = 5'd3;
        new_rd_preg_b = 6'd34;
        @(posedge clk); #1;
        check_reg(5'd2, 6'd33, "dual_write_a");
        check_reg(5'd3, 6'd34, "dual_write_b");

        // 4. x0 pinning: attempt to overwrite x0 on both lanes
        @(negedge clk);
        we            = 2'b11;
        rd_a          = 5'd0;
        new_rd_preg_a = 6'd40;
        rd_b          = 5'd0;
        new_rd_preg_b = 6'd41;
        @(posedge clk); #1;
        check_reg(5'd0, 6'd0, "x0_pinned");

        // 5. write after write priority: both lanes write x5 -> lane B (p36) must win
        @(negedge clk);
        we            = 2'b11;
        rd_a          = 5'd5;
        new_rd_preg_a = 6'd35;
        rd_b          = 5'd5;
        new_rd_preg_b = 6'd36;
        @(posedge clk); #1;
        check_reg(5'd5, 6'd36, "waw_lane_b_wins");

        // 6. must hold when we == 2'b00 (e.g., trap/stall cycle)
        @(negedge clk);
        we            = 2'b00;
        rd_a          = 5'd5;
        new_rd_preg_a = 6'd50;
        rd_b          = 5'd2;
        new_rd_preg_b = 6'd51;
        @(posedge clk); #1;
        check_reg(5'd5, 6'd36, "hold_we_0_x5");
        check_reg(5'd2, 6'd33, "hold_we_0_x2");

        if (errors == 0) $display("PASS: crat_tb completed with 0 errors.");
        else             $display("FAIL: crat_tb completed with %0d error(s).", errors);

        $finish;
    end

endmodule
