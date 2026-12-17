module free_list (
    input  logic clk,
    input  logic rst_n,

    input  logic [1:0] alloc_req,
    output logic       alloc_ready,

    output logic [5:0] alloc_preg0,
    output logic [5:0] alloc_preg1,

    // handle freed entries here
    input  logic [1:0] rob_free_valid,
    input  logic [5:0] rob_preg0,
    input  logic [5:0] rob_preg1,

    input  logic [1:0] rec_free_valid,
    input  logic [5:0] rec_preg0,
    input  logic [5:0] rec_preg1
);

    logic [47:0] bitmap, alloc_mask, return_mask;
    logic [5:0]  first_idx, second_idx;
    logic        first_valid, second_valid, two_free;

    always_comb begin

        first_valid  = 1'b0;
        first_idx    = 6'd0;
        second_valid = 1'b0;
        second_idx   = 6'd0;

        for (int i = 0; i < 48; i++) begin
            if (bitmap[i] == 1'b1 && !first_valid) begin
                first_valid = 1'b1;
                first_idx   = i[5:0];
            end
        end

        for (int j = 47; j >= 0; j--) begin
            if (bitmap[j] == 1'b1 && !second_valid) begin
                second_valid = 1'b1;
                second_idx   = j[5:0];
            end
        end

        // we need a guard if first_idx == second_idx here
        two_free = first_valid && second_valid && (first_idx != second_idx);
    end

    // handle the allocation mask here
    always_comb begin
        alloc_ready = 1'b0;
        alloc_preg0 = 6'd0;
        alloc_preg1 = 6'd0;
        alloc_mask  = 48'd0;

        case (alloc_req) 
            2'b00: begin
                alloc_ready = 1'b1;
            end
            2'b01: begin
                alloc_ready = first_valid;
                alloc_preg0 = first_idx;
                if (alloc_ready) alloc_mask = (48'd1 << first_idx);
            end
            2'b10: begin
                alloc_ready = first_valid;
                alloc_preg1 = first_idx;
                if (alloc_ready) alloc_mask = (48'd1 << first_idx);
            end
            2'b11: begin
                alloc_ready = two_free;
                alloc_preg0 = first_idx;
                alloc_preg1 = second_idx;
                if (alloc_ready) alloc_mask = (48'd1 << first_idx) | (48'd1 << second_idx);
            end
            default: begin
                alloc_ready = 1'b0;
            end
        endcase
    end

    // handle the return mask here
    always_comb begin
        return_mask = 48'd0;

        if (rob_free_valid[0]) return_mask |= (48'd1 << rob_preg0);
        if (rob_free_valid[1]) return_mask |= (48'd1 << rob_preg1);
        if (rec_free_valid[0]) return_mask |= (48'd1 << rec_preg0);
        if (rec_free_valid[1]) return_mask |= (48'd1 << rec_preg1);
    end

    // updating bitmask
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            // 1 means free, 0 means allocated
            // lower 32 regs are already alocated
            bitmap <= 48'hFFFF_0000_0000;
        end else begin
            bitmap <= (bitmap & ~alloc_mask) | return_mask;
        end
    end

endmodule