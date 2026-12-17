`timescale 1ns / 1ps

module free_list_tb();

    logic clk, rst_n, alloc_ready;
    logic [1:0] alloc_req, rob_free_valid, rec_free_valid;

    logic [5:0] alloc_preg0, alloc_preg1;
    logic [5:0] rob_preg0, rob_preg1;
    logic [5:0] rec_preg0, rec_preg1;

    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    free_list dut (
        .clk(clk),
        .rst_n(rst_n),
        
        .alloc_req(alloc_req),
        .alloc_ready(alloc_ready),

        .alloc_preg0(alloc_preg0),
        .alloc_preg1(alloc_preg1),

        .rob_free_valid(rob_free_valid),
        .rob_preg0(rob_preg0),
        .rob_preg1(rob_preg1),

        .rec_free_valid(rec_free_valid),
        .rec_preg0(rec_preg0),
        .rec_preg1(rec_preg1)
    );

        // helper: reset DUT and clear all inputs
    task automatic reset_dut();
        rst_n          = 1'b0;
        alloc_req      = 2'b00;
        rob_free_valid = 2'b00;
        rob_preg0      = 6'd0;
        rob_preg1      = 6'd0;
        rec_free_valid = 2'b00;
        rec_preg0      = 6'd0;
        rec_preg1      = 6'd0;
        repeat (2) @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;
    endtask

    // helper: drive inputs on negedge, wait for comb outputs, then check
    task automatic apply_and_check(
        input logic [1:0] req,
        input logic       exp_ready,
        input logic [1:0] rob_v, input logic [5:0] rp0, input logic [5:0] rp1,
        input logic [1:0] rec_v, input logic [5:0] cp0, input logic [5:0] cp1
    );
        @(negedge clk);
        alloc_req      = req;
        rob_free_valid = rob_v;
        rob_preg0      = rp0;
        rob_preg1      = rp1;
        rec_free_valid = rec_v;
        rec_preg0      = cp0;
        rec_preg1      = cp1;
        #1;
        if (alloc_ready !== exp_ready) begin
            $error("alloc_ready mismatch: req=%b got=%b exp=%b (bitmap=%h)",
                   req, alloc_ready, exp_ready, dut.bitmap);
        end
        @(posedge clk);
        #1;
    endtask

    initial begin

        // 1. reset state: 16 regs free (P32..P47), first=32, second=47
        reset_dut();
        @(negedge clk);
        alloc_req = 2'b11;
        #1;
        if (alloc_ready !== 1'b1 || alloc_preg0 !== 6'd32 || alloc_preg1 !== 6'd47)
            $error("Test 1 failed: ready=%b p0=%0d p1=%0d", alloc_ready, alloc_preg0, alloc_preg1);
        alloc_req = 2'b00;

        // 2. test all four alloc_req modes (2'b00, 2'b01, 2'b10, 2'b11)
        apply_and_check(2'b00, 1'b1, 2'b00, 0, 0, 2'b00, 0, 0); // 16 -> 16 free
        apply_and_check(2'b01, 1'b1, 2'b00, 0, 0, 2'b00, 0, 0); // 16 -> 15 free (P32)
        apply_and_check(2'b10, 1'b1, 2'b00, 0, 0, 2'b00, 0, 0); // 15 -> 14 free (P33 on preg1)
        apply_and_check(2'b11, 1'b1, 2'b00, 0, 0, 2'b00, 0, 0); // 14 -> 12 free (P34, P47)

        // 3. drain down to 1 free register (12 -> 2 -> ... -> 1)
        repeat (5) begin
            apply_and_check(2'b11, 1'b1, 2'b00, 0, 0, 2'b00, 0, 0); // 12 -> 2 free
        end
        apply_and_check(2'b01, 1'b1, 2'b00, 0, 0, 2'b00, 0, 0);     // 2 -> 1 free

        // 4. only 1 free: 2'b11 must stall, 2'b10 must succeed
        apply_and_check(2'b11, 1'b0, 2'b00, 0, 0, 2'b00, 0, 0);     // stall, stays 1 free
        apply_and_check(2'b10, 1'b1, 2'b00, 0, 0, 2'b00, 0, 0);     // 1 -> 0 free

        // 5. empty bitmap: 2'b01/10/11 stall, 2'b00 stays ready
        apply_and_check(2'b01, 1'b0, 2'b00, 0, 0, 2'b00, 0, 0);
        apply_and_check(2'b10, 1'b0, 2'b00, 0, 0, 2'b00, 0, 0);
        apply_and_check(2'b11, 1'b0, 2'b00, 0, 0, 2'b00, 0, 0);
        apply_and_check(2'b00, 1'b1, 2'b00, 0, 0, 2'b00, 0, 0);

        // 6. 4-way simultaneous return while empty: not visible until next cycle
        apply_and_check(2'b11, 1'b0, 2'b11, 6'd32, 6'd33, 2'b11, 6'd34, 6'd35); // 0 -> 4 free

        // 7. returned registers visible next cycle
        apply_and_check(2'b11, 1'b1, 2'b00, 0, 0, 2'b00, 0, 0); // 4 -> 2 free
        apply_and_check(2'b11, 1'b1, 2'b00, 0, 0, 2'b00, 0, 0); // 2 -> 0 free

        // 8. simultaneous 2-way alloc + 2-way return on non-empty bitmap
        apply_and_check(2'b00, 1'b1, 2'b11, 6'd36, 6'd37, 2'b00, 0, 0);         // 0 -> 2 free
        apply_and_check(2'b11, 1'b1, 2'b00, 0, 0, 2'b11, 6'd38, 6'd39);         // 2 -> 2 free
        if (dut.bitmap !== ((48'd1 << 38) | (48'd1 << 39)))
            $error("Test 8 failed: expected only P38 and P39 free, got bitmap=%h", dut.bitmap);

        $display("All free_list_tb tests completed.");
        $finish;
    end


endmodule