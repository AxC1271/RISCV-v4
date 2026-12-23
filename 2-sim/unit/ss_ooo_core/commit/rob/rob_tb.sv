`timescale 1ns / 1ps

module rob_tb();

    logic clk, rst_n;

    // dispatch
    logic [1:0] alloc_valid;
    logic       alloc_has_rd_a, alloc_has_rd_b;
    logic [4:0] alloc_rd_a, alloc_rd_b;
    logic [5:0] alloc_new_rd_preg_a, alloc_new_rd_preg_b;
    logic [5:0] alloc_old_rd_preg_a, alloc_old_rd_preg_b;
    logic       alloc_is_store_a, alloc_is_store_b;
    logic       alloc_is_branch_a, alloc_is_branch_b;

    // status / alloc idx
    logic       rob_full;
    logic       can_alloc_1;
    logic [3:0] alloc_idx_a, alloc_idx_b;

    // writeback
    logic [1:0] wb_valid;
    logic [3:0] wb_rob_idx_a, wb_rob_idx_b;
    logic       wb_exc_a, wb_exc_b;
    logic [3:0] wb_exc_code_a, wb_exc_code_b;

    // squash
    logic       squash_valid;
    logic [3:0] squash_rob_idx;

    // recovery buffer push
    logic [1:0] rec_push_valid;
    logic [5:0] rec_push_preg0, rec_push_preg1;

    // commit peek
    logic [1:0] head_valid, head_done, head_has_rd;
    logic [4:0] head_rd_a, head_rd_b;
    logic [5:0] head_new_rd_preg_a, head_new_rd_preg_b;
    logic [5:0] head_old_rd_preg_a, head_old_rd_preg_b;
    logic [1:0] head_is_store, head_exc;
    logic [3:0] head_exc_code_a, head_exc_code_b;

    // commit advance
    logic [1:0] retire_en;

    int errors = 0;

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    rob dut (
        .clk(clk),
        .rst_n(rst_n),
        .alloc_valid(alloc_valid),
        .alloc_has_rd_a(alloc_has_rd_a),
        .alloc_has_rd_b(alloc_has_rd_b),
        .alloc_rd_a(alloc_rd_a),
        .alloc_rd_b(alloc_rd_b),
        .alloc_new_rd_preg_a(alloc_new_rd_preg_a),
        .alloc_new_rd_preg_b(alloc_new_rd_preg_b),
        .alloc_old_rd_preg_a(alloc_old_rd_preg_a),
        .alloc_old_rd_preg_b(alloc_old_rd_preg_b),
        .alloc_is_store_a(alloc_is_store_a),
        .alloc_is_store_b(alloc_is_store_b),
        .alloc_is_branch_a(alloc_is_branch_a),
        .alloc_is_branch_b(alloc_is_branch_b),
        .rob_full(rob_full),
        .can_alloc_1(can_alloc_1),
        .alloc_idx_a(alloc_idx_a),
        .alloc_idx_b(alloc_idx_b),
        .wb_valid(wb_valid),
        .wb_rob_idx_a(wb_rob_idx_a),
        .wb_rob_idx_b(wb_rob_idx_b),
        .wb_exc_a(wb_exc_a),
        .wb_exc_b(wb_exc_b),
        .wb_exc_code_a(wb_exc_code_a),
        .wb_exc_code_b(wb_exc_code_b),
        .squash_valid(squash_valid),
        .squash_rob_idx(squash_rob_idx),
        .rec_push_valid(rec_push_valid),
        .rec_push_preg0(rec_push_preg0),
        .rec_push_preg1(rec_push_preg1),
        .head_valid(head_valid),
        .head_done(head_done),
        .head_has_rd(head_has_rd),
        .head_rd_a(head_rd_a),
        .head_rd_b(head_rd_b),
        .head_new_rd_preg_a(head_new_rd_preg_a),
        .head_new_rd_preg_b(head_new_rd_preg_b),
        .head_old_rd_preg_a(head_old_rd_preg_a),
        .head_old_rd_preg_b(head_old_rd_preg_b),
        .head_is_store(head_is_store),
        .head_exc(head_exc),
        .head_exc_code_a(head_exc_code_a),
        .head_exc_code_b(head_exc_code_b),
        .retire_en(retire_en)
    );

    // reset helper function
    task automatic clear_inputs();
        alloc_valid         = 2'b00;
        alloc_has_rd_a      = 1'b0; alloc_has_rd_b      = 1'b0;
        alloc_rd_a          = 5'd0; alloc_rd_b          = 5'd0;
        alloc_new_rd_preg_a = 6'd0; alloc_new_rd_preg_b = 6'd0;
        alloc_old_rd_preg_a = 6'd0; alloc_old_rd_preg_b = 6'd0;
        alloc_is_store_a    = 1'b0; alloc_is_store_b    = 1'b0;
        alloc_is_branch_a   = 1'b0; alloc_is_branch_b   = 1'b0;
        wb_valid            = 2'b00;
        wb_rob_idx_a        = 4'd0; wb_rob_idx_b        = 4'd0;
        wb_exc_a            = 1'b0; wb_exc_b            = 1'b0;
        wb_exc_code_a       = 4'd0; wb_exc_code_b       = 4'd0;
        squash_valid        = 1'b0;
        squash_rob_idx      = 4'd0;
        retire_en           = 2'b00;
    endtask

    task automatic check_bit(input logic got, input logic exp, input string label);
        if (got !== exp) begin
            $display("[FAIL] %s: expected %b, got %b", label, exp, got);
            errors++;
        end
    endtask

    task automatic check_vec(input logic [5:0] got, input logic [5:0] exp, input string label);
        if (got !== exp) begin
            $display("[FAIL] %s: expected %0d, got %0d", label, exp, got);
            errors++;
        end
    endtask

    // track recovery buffer pushes during squash
    int rec_push_count = 0;
    logic [5:0] rec_log [15:0];

    always @(posedge clk) begin
        if (rst_n) begin
            if (rec_push_valid[0]) begin
                rec_log[rec_push_count] = rec_push_preg0;
                rec_push_count++;
            end
            if (rec_push_valid[1]) begin
                rec_log[rec_push_count] = rec_push_preg1;
                rec_push_count++;
            end
        end
    end

    logic [3:0] branch_idx;

    initial begin
        clear_inputs();
        rst_n = 1'b0;
        repeat (2) @(posedge clk);
        #1;

        // 1. do reset checks
        check_bit(rob_full,      1'b0, "reset_rob_full");
        check_bit(can_alloc_1,   1'b1, "reset_can_alloc_1");
        check_bit(head_valid[0], 1'b0, "reset_head_valid_0");
        check_bit(head_valid[1], 1'b0, "reset_head_valid_1");
        check_vec({2'b00, alloc_idx_a}, 6'd0, "reset_alloc_idx_a");
        check_vec({2'b00, alloc_idx_b}, 6'd1, "reset_alloc_idx_b");

        rst_n = 1'b1;

        // 2. 2-wide allocation: slot 0 (x1 -> p32, old p1), slot 1 (x2 -> p33, old p2)
        @(negedge clk);
        alloc_valid         = 2'b11;
        alloc_has_rd_a      = 1'b1; alloc_rd_a = 5'd1; alloc_new_rd_preg_a = 6'd32; alloc_old_rd_preg_a = 6'd1;
        alloc_has_rd_b      = 1'b1; alloc_rd_b = 5'd2; alloc_new_rd_preg_b = 6'd33; alloc_old_rd_preg_b = 6'd2;
        @(posedge clk); #1;
        clear_inputs();

        check_bit(head_valid[0], 1'b1, "alloc_head_valid_0");
        check_bit(head_valid[1], 1'b1, "alloc_head_valid_1");
        check_bit(head_done[0],  1'b0, "alloc_head_done_0");
        check_bit(head_done[1],  1'b0, "alloc_head_done_1");
        check_vec(head_new_rd_preg_a, 6'd32, "alloc_new_preg_a");
        check_vec(head_new_rd_preg_b, 6'd33, "alloc_new_preg_b");

        // 3. ooo writeback: complete slot 1 first
        @(negedge clk);
        wb_valid     = 2'b01;
        wb_rob_idx_a = 4'd1;
        @(posedge clk); #1;
        clear_inputs();

        check_bit(head_done[0], 1'b0, "ooo_wb_slot0_still_not_done");
        check_bit(head_done[1], 1'b1, "ooo_wb_slot1_done");

        // now complete slot 0 and verify both are ready
        @(negedge clk);
        wb_valid     = 2'b01;
        wb_rob_idx_a = 4'd0;
        @(posedge clk); #1;
        clear_inputs();

        check_bit(head_done[0], 1'b1, "wb_slot0_done");
        check_bit(head_done[1], 1'b1, "wb_slot1_done");

        // retire both
        @(negedge clk);
        retire_en = 2'b11;
        @(posedge clk); #1;
        clear_inputs();

        check_bit(head_valid[0], 1'b0, "retire_both_empty_0");
        check_bit(head_valid[1], 1'b0, "retire_both_empty_1");

        // 4. branch mispredict squash (option a walk-back)
        // dispatch branch at slot 2, wrong-path inst at slot 3 (x3 -> p40)
        @(negedge clk);
        branch_idx          = alloc_idx_a;
        alloc_valid         = 2'b11;
        alloc_is_branch_a   = 1'b1; alloc_has_rd_a = 1'b0;
        alloc_has_rd_b      = 1'b1; alloc_rd_b = 5'd3; alloc_new_rd_preg_b = 6'd40; alloc_old_rd_preg_b = 6'd3;
        @(posedge clk); #1;
        clear_inputs();

        // dispatch 2 more wrong-path insts: slot 4 (x0 -> p41, should NOT push), slot 5 (x4 -> p42)
        @(negedge clk);
        alloc_valid         = 2'b11;
        alloc_has_rd_a      = 1'b1; alloc_rd_a = 5'd0; alloc_new_rd_preg_a = 6'd41; alloc_old_rd_preg_a = 6'd0;
        alloc_has_rd_b      = 1'b1; alloc_rd_b = 5'd4; alloc_new_rd_preg_b = 6'd42; alloc_old_rd_preg_b = 6'd4;
        @(posedge clk); #1;
        clear_inputs();

        // trigger squash at branch_idx
        rec_push_count = 0;
        @(negedge clk);
        squash_valid   = 1'b1;
        squash_rob_idx = branch_idx;
        @(posedge clk); #1;
        clear_inputs();

        // should now transition to SQUASHING state (rob_full == 1)
        check_bit(rob_full, 1'b1, "squash_stalls_rob_full");

        // wait up to 6 cycles for walk-back to finish
        repeat (6) begin
            @(posedge clk); #1;
        end

        // branch at head must remain valid; wrong-path entries must be gone
        check_bit(rob_full,      1'b0, "post_squash_rob_not_full");
        check_bit(head_valid[0], 1'b1, "post_squash_branch_still_valid");
        check_bit(head_valid[1], 1'b0, "post_squash_wrong_path_cleared");

        // check recovery pushes: expect 2 pushes (p42, p40) and NOT p41 (x0)
        if (rec_push_count !== 2) begin
            $display("[FAIL] rec_push_count: expected 2 (p42, p40), got %0d", rec_push_count);
            errors++;
        end else begin
            check_vec(rec_log[0], 6'd42, "rec_push_0_p42");
            check_vec(rec_log[1], 6'd40, "rec_push_1_p40");
        end

        if (errors == 0) $display("PASS: rob_tb completed with 0 errors.");
        else             $display("FAIL: rob_tb completed with %0d error(s).", errors);

        $finish;
    end

endmodule
