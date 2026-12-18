module recovery_buffer # (
    parameter DEPTH = 16
)(
    input  logic clk,
    input  logic rst_n,

    // push side from reorder buffer
    // on a branch misprediction
    input  logic [1:0] push_valid,
    input  logic [5:0] push_preg0,
    input  logic [5:0] push_preg1,
    output logic       full,

    // drain side to free list
    output logic [1:0] rec_free_valid,
    output logic [5:0] rec_preg0,
    output logic [5:0] rec_preg1
);

    localparam int ADDR_W = $clog2(DEPTH);

    logic [5:0]      mem [0:DEPTH-1];
    logic [ADDR_W:0] head_ptr, tail_ptr, count;
    logic [1:0]      num_pushed, num_popped;

    logic [ADDR_W-1:0] head_idx0, head_idx1;
    logic [ADDR_W-1:0] tail_idx0, tail_idx1;

    assign count     = tail_ptr - head_ptr;
    assign head_idx0 = head_ptr[ADDR_W-1:0];
    assign head_idx1 = head_ptr[ADDR_W-1:0] + {{(ADDR_W-1){1'b0}}, 1'b1};
    assign tail_idx0 = tail_ptr[ADDR_W-1:0];
    assign tail_idx1 = tail_ptr[ADDR_W-1:0] + {{(ADDR_W-1){1'b0}}, 1'b1};

    // high when fewer than 2 slots remain so a 2-way push never overflows
    assign full = (count >= (DEPTH - 1));

    // combinational drain
    always_comb begin
        rec_free_valid = 2'b00;
        rec_preg0      = 6'd0;
        rec_preg1      = 6'd0;
        num_popped     = 2'd0;

        if (count == 1) begin
            rec_free_valid = 2'b01;
            rec_preg0      = mem[head_idx0];
            num_popped     = 2'd1;
        end else if (count >= 2) begin
            rec_free_valid = 2'b11;
            rec_preg0      = mem[head_idx0];
            rec_preg1      = mem[head_idx1];
            num_popped     = 2'd2;
        end
    end

    // decode how many entries are being pushed
    always_comb begin
        case (push_valid)
            2'b01,
            2'b10:   num_pushed = 2'd1;
            2'b11:   num_pushed = 2'd2;
            default: num_pushed = 2'd0;
        endcase
    end

    // update pointers
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            head_ptr <= '0;
            tail_ptr <= '0;
        end else begin
            head_ptr <= head_ptr + num_popped;
            tail_ptr <= tail_ptr + num_pushed;
        end
    end

    // handle writes (handles 2'b01, 2'b10, and 2'b11 cleanly)
    always_ff @(posedge clk) begin
        case (push_valid)
            2'b01: mem[tail_idx0] <= push_preg0;
            2'b10: mem[tail_idx0] <= push_preg1; // pack into tail_idx0!
            2'b11: begin
                mem[tail_idx0] <= push_preg0;
                mem[tail_idx1] <= push_preg1;
            end
            default: ; // 2'b00: do nothing
        endcase
    end
endmodule