`timescale 1ns / 1ps

module recovery_buffer_tb();

    logic clk, rst_n;
    logic [1:0] push_valid, rec_free_valid;
    logic [5:0] push_preg0, push_preg1, rec_preg0, rec_preg1;
    logic full;

    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    recovery_buffer dut (
        .clk(clk),
        .rst_n(rst_n),
        
        .push_valid(push_valid),
        .push_preg0(push_preg0),
        .push_preg1(push_preg1),
        .full(full),
        
        .rec_free_valid(rec_free_valid),
        .rec_preg0(rec_preg0),
        .rec_preg1(rec_preg1)
    );

    // helper: reset DUT and clear all inputs
    task automatic reset_dut();
        rst_n      = 1'b0;
        push_valid = 2'd0;
        push_preg0 = 6'd0;
        push_preg1 = 6'd0;
        repeat (2) @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;
    endtask

    // helper: drive push inputs on negedge, wait for posedge, then clear push_valid
    task automatic push_cycle(
        input logic [1:0] v,
        input logic [5:0] p0,
        input logic [5:0] p1
    );
        @(negedge clk);
        push_valid = v;
        push_preg0 = p0;
        push_preg1 = p1;
        @(posedge clk);
        #1;
        push_valid = 2'b00;
    endtask

    // helper: check combinational show-ahead drain outputs
    task automatic check_drain(
        input string      tag,
        input logic [1:0] exp_v,
        input logic [5:0] exp_p0,
        input logic [5:0] exp_p1
    );
        if (rec_free_valid !== exp_v || rec_preg0 !== exp_p0 || rec_preg1 !== exp_p1) begin
            $error("[%s] drain mismatch: got v=%b (%0d,%0d), exp v=%b (%0d,%0d)",
                   tag, rec_free_valid, rec_preg0, rec_preg1, exp_v, exp_p0, exp_p1);
        end
    endtask

    initial begin
        reset_dut();

        // 1. reset state: empty, not full, no drain
        #1;
        check_drain("Reset", 2'b00, 6'd0, 6'd0);
        if (full !== 1'b0) $error("[Reset] expected full=0, got %b", full);

        // 2. single push on lane 0 (2'b01), then auto-drain next cycle
        push_cycle(2'b01, 6'd32, 6'd0);
        check_drain("Push 01", 2'b01, 6'd32, 6'd0);
        push_cycle(2'b00, 6'd0, 6'd0);
        check_drain("After drain 01", 2'b00, 6'd0, 6'd0);

        // 3. single push on lane 1 (2'b10): must pack push_preg1 into rec_preg0 with no bubble
        push_cycle(2'b10, 6'd0, 6'd33);
        check_drain("Push 10 pack", 2'b01, 6'd33, 6'd0);
        push_cycle(2'b00, 6'd0, 6'd0);
        check_drain("After drain 10", 2'b00, 6'd0, 6'd0);

        // 4. dual push (2'b11): both IDs appear on rec_preg0 and rec_preg1
        push_cycle(2'b11, 6'd34, 6'd35);
        check_drain("Push 11", 2'b11, 6'd34, 6'd35);

        // 5. simultaneous 2-way push + 2-way drain: steady-state throughput
        //    P34/P35 drain on this posedge while P36/P37 are pushed
        push_cycle(2'b11, 6'd36, 6'd37);
        check_drain("Simul push+drain", 2'b11, 6'd36, 6'd37);

        // 6. push 1 while draining 2: count goes 2 -> 1
        push_cycle(2'b01, 6'd38, 6'd0);
        check_drain("Drain 2 push 1", 2'b01, 6'd38, 6'd0);

        // 7. drain to empty
        push_cycle(2'b00, 6'd0, 6'd0);
        check_drain("Empty again", 2'b00, 6'd0, 6'd0);

        // 8. wrap-around stress test across DEPTH=16 boundary (20 cycles of 2-way push+drain)
        for (int i = 0; i < 20; i++) begin
            logic [5:0] p0, p1;
            p0 = 6'd16 + i[5:0];
            p1 = 6'd32 + (i[5:0] & 6'h0F);
            push_cycle(2'b11, p0, p1);
            check_drain("Wrap-around", 2'b11, p0, p1);
        end

        // Final drain
        push_cycle(2'b00, 6'd0, 6'd0);
        check_drain("Final empty", 2'b00, 6'd0, 6'd0);

        $display("All recovery_buffer_tb tests completed.");
        $finish;
    end

endmodule
