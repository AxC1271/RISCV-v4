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
    task check_reads();

    endtask
    
    // drives we, rd_a/new_rd_preg_a, 
    // rd_b/new_rd_preg_b, ckpt_save, etc.
    // on negedge clk, waits for posedge clk,
    // then clears we, ckpt_save, and ckpt_restore
    // back to 0 so nothing double fires
    task step_write();

    endtask

    initial begin
        reset_dut();
    end

endmodule