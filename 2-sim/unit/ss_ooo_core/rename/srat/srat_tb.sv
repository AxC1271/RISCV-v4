`timescale 1ns / 1ps

module srat_tb();

    logic clk, rst_n;

    logic [4:0] rs1_a, rs2_a, rd_a, rs1_b, rs2_b, rd_b;
    logic [5:0] preg1_a, preg2_a, preg1_b, preg2_b;
    logic [5:0] old_rd_preg_a, old_rd_preg_b, new_rd_preg_a, new_rd_preg_b;
    logic [1:0] we, ckpt_save_id, ckpt_restore_id;
    logic ckpt_save, ckpt_restore;

    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    srat dut (
        .clk(clk),
        .rst_n(rst_n),
        .rs1_a(rs1_a),
        .rs2_a(rs2_a),
        .rd_a(rd_a),
        .rs1_b(rs1_b),
        .rs2_b(rs2_b),
        .rd_b(rd_b),

        .preg1_a(preg1_a),
        .preg2_a(preg2_a),
        .preg1_b(preg1_b),
        .preg2_b(preg2_b),

        .old_rd_preg_a(old_rd_preg_a),
        .old_rd_preg_b(old_rd_preg_b),

        .we(we),
        .new_rd_preg_a(new_rd_preg_a),
        .new_rd_preg_b(new_rd_preg_b),

        .ckpt_save(ckpt_save),
        .ckpt_save_id(ckpt_save_id),
        .ckpt_restore(ckpt_restore),
        .ckpt_restore_id(ckpt_restore_id)
    );

    // first helper, boilerplate
    task automatic reset_dut();
        rst_n = 1'b0;

        rs1_a = 5'd0;
        rs2_a = 5'd0;
        rd_a  = 5'd0;
        
        rs1_b = 5'd0;
        rs2_b = 5'd0;
        rd_b  = 5'd0;

        we            = 2'd0;
        new_rd_preg_a = 6'd0;
        new_rd_preg_b = 6'd0;

        ckpt_save       = 1'b0;
        ckpt_save_id    = 2'd0;
        ckpt_restore    = 1'b0;
        ckpt_restore_id = 2'd0;

        repeat (2) @(posedge clk);
        @(negedge clk);

        rst_n = 1'b1;
    endtask

    // sets rs1_a, rs2_a ... at negedge
    // or immediately after a reset/write,
    // then compares all 6 outputs against
    // expected values
    task automatic check_reads(
        input string      tag,
        input logic [4:0] in_rs1_a, in_rs2_a, in_rd_a,
        input logic [4:0] in_rs1_b, in_rs2_b, in_rd_b,
        input logic [5:0] exp_p1_a, exp_p2_a, exp_old_a,
        input logic [5:0] exp_p1_b, exp_p2_b, exp_old_b
    );
        rs1_a = in_rs1_a;
        rs2_a = in_rs2_a;
        rd_a  = in_rd_a;
        rs1_b = in_rs1_b;
        rs2_b = in_rs2_b;
        rd_b  = in_rd_b;
        #1;
        if (preg1_a !== exp_p1_a || preg2_a !== exp_p2_a || old_rd_preg_a !== exp_old_a ||
            preg1_b !== exp_p1_b || preg2_b !== exp_p2_b || old_rd_preg_b !== exp_old_b) begin
            $error("[%s] read mismatch: got (%0d,%0d,old=%0d | %0d,%0d,old=%0d), exp (%0d,%0d,old=%0d | %0d,%0d,old=%0d)",
                   tag,
                   preg1_a, preg2_a, old_rd_preg_a, preg1_b, preg2_b, old_rd_preg_b,
                   exp_p1_a, exp_p2_a, exp_old_a, exp_p1_b, exp_p2_b, exp_old_b);
        end
    endtask
    
    // drives we, rd_a/new_rd_preg_a, 
    // rd_b/new_rd_preg_b, ckpt_save, etc.
    // on negedge clk, waits for posedge clk,
    // then clears we, ckpt_save, and ckpt_restore
    // back to 0 so nothing double fires
    task automatic step_write(
        input logic [1:0] in_we,
        input logic [4:0] in_rd_a, input logic [5:0] in_new_a,
        input logic [4:0] in_rd_b, input logic [5:0] in_new_b,
        input logic       in_save, input logic [1:0] in_save_id,
        input logic       in_rest, input logic [1:0] in_rest_id
    );
        @(negedge clk);
        we              = in_we;
        rd_a            = in_rd_a;
        new_rd_preg_a   = in_new_a;
        rd_b            = in_rd_b;
        new_rd_preg_b   = in_new_b;
        ckpt_save       = in_save;
        ckpt_save_id    = in_save_id;
        ckpt_restore    = in_rest;
        ckpt_restore_id = in_rest_id;

        @(posedge clk);
        #1;
        we           = 2'b00;
        ckpt_save    = 1'b0;
        ckpt_restore = 1'b0;
    endtask

    initial begin
        reset_dut();

        // 1. reset identity mapping: x[i] -> P[i] across all 32 entries
        for (int i = 0; i < 32; i++) begin
            check_reads("Reset", i[4:0], i[4:0], i[4:0], i[4:0], i[4:0], i[4:0],
                                 i[5:0], i[5:0], i[5:0], i[5:0], i[5:0], i[5:0]);
        end

        // 2. normal 2-way write: x1 -> P32 (lane a), x2 -> P33 (lane b)
        step_write(2'b11, 5'd1, 6'd32, 5'd2, 6'd33, 1'b0, 2'd0, 1'b0, 2'd0);
        check_reads("Normal 2-way", 5'd1, 5'd2, 5'd1, 5'd2, 5'd3, 5'd2,
                                    6'd32, 6'd33, 6'd32, 6'd33, 6'd3, 6'd33);

        // 3. x0 hardwired protection: writes to x0 on both lanes must be ignored
        step_write(2'b11, 5'd0, 6'd34, 5'd0, 6'd35, 1'b0, 2'd0, 1'b0, 2'd0);
        check_reads("x0 guard", 5'd0, 5'd0, 5'd0, 5'd0, 5'd1, 5'd2,
                                6'd0, 6'd0, 6'd0, 6'd0, 6'd32, 6'd33);

        // 4. same-cycle WAW: both lanes write x5; lane b (younger) must win
        step_write(2'b11, 5'd5, 6'd36, 5'd5, 6'd37, 1'b0, 2'd0, 1'b0, 2'd0);
        check_reads("WAW lane b wins", 5'd5, 5'd1, 5'd5, 5'd5, 5'd2, 5'd5,
                                       6'd37, 6'd32, 6'd37, 6'd37, 6'd33, 6'd37);

        // 5. checkpoint save must capture pre-write state (x6=P6, x7=P7), not same-cycle writes (P38, P39)
        step_write(2'b11, 5'd6, 6'd38, 5'd7, 6'd39, 1'b1, 2'd1, 1'b0, 2'd0);
        check_reads("Post-save live", 5'd6, 5'd7, 5'd6, 5'd1, 5'd2, 5'd5,
                                      6'd38, 6'd39, 6'd38, 6'd32, 6'd33, 6'd37);

        // 6. save a second checkpoint (slot 2) to verify checkpoints do not clobber each other
        step_write(2'b01, 5'd8, 6'd40, 5'd0, 6'd0, 1'b1, 2'd2, 1'b0, 2'd0);

        // 7. restore priority: assert ckpt_restore=1 (slot 1) with simultaneous we=11 and ckpt_save=1
        //    x6/x7/x8 must revert to P6/P7/P8, and the simultaneous write to x9->P41 must be ignored
        step_write(2'b11, 5'd9, 6'd41, 5'd10, 6'd42, 1'b1, 2'd3, 1'b1, 2'd1);
        check_reads("Restore priority", 5'd6, 5'd7, 5'd8, 5'd9, 5'd10, 5'd5,
                                        6'd6, 6'd7, 6'd8, 6'd9, 6'd10, 6'd37);

        // 8. verify slot 2 still holds pre-step-6 state (x6=P38, x7=P39, x8=P8)
        step_write(2'b00, 5'd0, 6'd0, 5'd0, 6'd0, 1'b0, 2'd0, 1'b1, 2'd2);
        check_reads("Slot 2 intact", 5'd6, 5'd7, 5'd8, 5'd1, 5'd2, 5'd5,
                                     6'd38, 6'd39, 6'd8, 6'd32, 6'd33, 6'd37);

        $display("All srat_tb tests completed.");
        $finish;
    end

endmodule
