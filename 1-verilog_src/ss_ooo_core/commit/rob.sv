module rob (
    input  logic clk,
    input  logic rst_n,

    // dispatch
    input  logic [1:0] alloc_valid,
    input  logic       alloc_has_rd_a,
    input  logic       alloc_has_rd_b,
    input  logic [4:0] alloc_rd_a,
    input  logic [4:0] alloc_rd_b,

    // entries for incoming instructions
    // new go to crat, old go to free list
    input  logic [5:0] alloc_new_rd_preg_a,
    input  logic [5:0] alloc_new_rd_preg_b,
    input  logic [5:0] alloc_old_rd_preg_a,
    input  logic [5:0] alloc_old_rd_preg_b,
    input  logic       alloc_is_store_a,
    input  logic       alloc_is_store_b,
    input  logic       alloc_is_branch_a,
    input  logic       alloc_is_branch_b,

    // rob status flags for alloc
    // either rob cannot accept 2 entries or is squashing
    output logic       rob_full,
    output logic       can_alloc_1,
    output logic [3:0] alloc_idx_a,
    output logic [3:0] alloc_idx_b,

    // writeback for cdb and lsu
    input  logic [1:0] wb_valid,
    input  logic [3:0] wb_rob_idx_a,
    input  logic [3:0] wb_rob_idx_b,
    input  logic       wb_exc_a,
    input  logic       wb_exc_b,
    input  logic [3:0] wb_exc_code_a,
    input  logic [3:0] wb_exc_code_b,

    // branch mispredict metadata
    input  logic       squash_valid,
    input  logic [3:0] squash_rob_idx,

    // to recovery buffer
    output logic [1:0] rec_push_valid,
    output logic [5:0] rec_push_preg0,
    output logic [5:0] rec_push_preg1,

    // commit output ports
    output logic [1:0] head_valid,
    output logic [1:0] head_done,
    output logic [1:0] head_has_rd,
    output logic [4:0] head_rd_a,
    output logic [4:0] head_rd_b,
    output logic [5:0] head_new_rd_preg_a,
    output logic [5:0] head_new_rd_preg_b,
    output logic [5:0] head_old_rd_preg_a,
    output logic [5:0] head_old_rd_preg_b,
    output logic [1:0] head_is_store,
    output logic [1:0] head_exc,
    output logic [3:0] head_exc_code_a,
    output logic [3:0] head_exc_code_b,

    // commit advance
    input  logic [1:0] retire_en
);

    typedef enum logic {
        NORMAL,
        SQUASHING
    } rob_state_t;

    rob_state_t curr_state, next_state;

    // Parallel arrays for iverilog -g2012 compatibility
    logic       ent_valid       [15:0];
    logic       ent_done        [15:0];
    logic       ent_has_rd      [15:0];
    logic [4:0] ent_rd          [15:0];
    logic [5:0] ent_new_rd_preg [15:0];
    logic [5:0] ent_old_rd_preg [15:0];
    logic       ent_is_store    [15:0];
    logic       ent_is_branch   [15:0];
    logic       ent_exception   [15:0];
    logic [3:0] ent_exc_code    [15:0];

    logic [4:0] head_ptr, tail_ptr;
    logic [3:0] squash_target_idx;

    // internal status & pointer math
    logic [4:0] used_entries;
    logic [4:0] free_entries;
    logic       is_empty_raw;

    // 2-wide walkback helper signals
    logic [4:0] tail_m1, tail_m2;
    logic [3:0] idx_m1, idx_m2;
    logic       can_walk_1, can_walk_2;
    logic       squash_done;

    always_comb begin
        // occupancy calculation using wrap-bit pointers
        used_entries = tail_ptr - head_ptr;
        free_entries = 5'd16 - used_entries;
        is_empty_raw = (used_entries == 5'd0);

        // allocation availability (block 2-wide alloc if < 2 free, squashing, or flush trigger)
        rob_full    = (free_entries < 5'd2) || (curr_state == SQUASHING) || squash_valid;
        can_alloc_1 = (free_entries >= 5'd1) && (curr_state == NORMAL) && !squash_valid;

        alloc_idx_a = tail_ptr[3:0];
        alloc_idx_b = tail_ptr[3:0] + 4'd1;

        // commit / head readouts (2-wide)
        head_valid[0]      = (curr_state == NORMAL) && ent_valid[head_ptr[3:0]];
        head_done[0]       = ent_done[head_ptr[3:0]];
        head_has_rd[0]     = ent_has_rd[head_ptr[3:0]];
        head_rd_a          = ent_rd[head_ptr[3:0]];
        head_new_rd_preg_a = ent_new_rd_preg[head_ptr[3:0]];
        head_old_rd_preg_a = ent_old_rd_preg[head_ptr[3:0]];
        head_is_store[0]   = ent_is_store[head_ptr[3:0]];
        head_exc[0]        = ent_exception[head_ptr[3:0]];
        head_exc_code_a    = ent_exc_code[head_ptr[3:0]];

        head_valid[1]      = (curr_state == NORMAL) && (used_entries >= 5'd2) && ent_valid[head_ptr[3:0] + 4'd1];
        head_done[1]       = ent_done[head_ptr[3:0] + 4'd1];
        head_has_rd[1]     = ent_has_rd[head_ptr[3:0] + 4'd1];
        head_rd_b          = ent_rd[head_ptr[3:0] + 4'd1];
        head_new_rd_preg_b = ent_new_rd_preg[head_ptr[3:0] + 4'd1];
        head_old_rd_preg_b = ent_old_rd_preg[head_ptr[3:0] + 4'd1];
        head_is_store[1]   = ent_is_store[head_ptr[3:0] + 4'd1];
        head_exc[1]        = ent_exception[head_ptr[3:0] + 4'd1];
        head_exc_code_b    = ent_exc_code[head_ptr[3:0] + 4'd1];

        // 2-wide tail walkback calculation for SQUASHING state
        // squash_target_idx is the mispredicted branch itself (which stays valid)
        tail_m1 = tail_ptr - 5'd1;
        tail_m2 = tail_ptr - 5'd2;
        idx_m1  = tail_m1[3:0];
        idx_m2  = tail_m2[3:0];

        can_walk_1  = (curr_state == SQUASHING) && !is_empty_raw && (idx_m1 != squash_target_idx);
        can_walk_2  = can_walk_1 && (used_entries >= 5'd2) && (idx_m2 != squash_target_idx);
        squash_done = (curr_state == SQUASHING) && (!can_walk_1);

        // push speculative new_rd_pregs back to recovery buffer (skip x0)
        rec_push_valid = 2'b00;
        rec_push_preg0 = 6'd0;
        rec_push_preg1 = 6'd0;

        if (can_walk_1) begin
            rec_push_valid[0] = ent_valid[idx_m1] && ent_has_rd[idx_m1] && (ent_rd[idx_m1] != 5'd0);
            rec_push_preg0    = ent_new_rd_preg[idx_m1];
        end
        if (can_walk_2) begin
            rec_push_valid[1] = ent_valid[idx_m2] && ent_has_rd[idx_m2] && (ent_rd[idx_m2] != 5'd0);
            rec_push_preg1    = ent_new_rd_preg[idx_m2];
        end
    end

    // state register
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) curr_state <= NORMAL;
        else        curr_state <= next_state;
    end

    // next-state logic
    always_comb begin
        next_state = curr_state;
        case (curr_state)
            NORMAL: begin
                if (squash_valid) begin
                    next_state = SQUASHING;
                end
            end
            SQUASHING: begin
                if (squash_done) begin
                    next_state = NORMAL;
                end
            end
            default: next_state = NORMAL;
        endcase
    end

    logic [1:0] num_retire;
    logic [1:0] num_alloc;

    always_comb begin
        if (retire_en == 2'b11)   num_retire = 2'd2;
        else if (retire_en[0])    num_retire = 2'd1;
        else                      num_retire = 2'd0;

        if (alloc_valid == 2'b11) num_alloc = 2'd2;
        else if (alloc_valid[0])  num_alloc = 2'd1;
        else                      num_alloc = 2'd0;
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (int i = 0; i < 16; i++) begin
                ent_valid[i] <= 1'b0;
            end
            head_ptr          <= 5'd0;
            tail_ptr          <= 5'd0;
            squash_target_idx <= 4'd0;
        end else begin
            // latch squash target on mispredict trigger
            if (curr_state == NORMAL && squash_valid) begin
                squash_target_idx <= squash_rob_idx;
            end

            // writeback (common data bus or lsu)
            if (wb_valid[0] && ent_valid[wb_rob_idx_a]) begin
                ent_done[wb_rob_idx_a]      <= 1'b1;
                ent_exception[wb_rob_idx_a] <= wb_exc_a;
                ent_exc_code[wb_rob_idx_a]  <= wb_exc_code_a;
            end
            if (wb_valid[1] && ent_valid[wb_rob_idx_b]) begin
                ent_done[wb_rob_idx_b]      <= 1'b1;
                ent_exception[wb_rob_idx_b] <= wb_exc_b;
                ent_exc_code[wb_rob_idx_b]  <= wb_exc_code_b;
            end

            if (curr_state == SQUASHING) begin
                // walk backwards 2 entries/cycle until reaching squash_target_idx
                if (can_walk_2) begin
                    ent_valid[idx_m1] <= 1'b0;
                    ent_valid[idx_m2] <= 1'b0;
                    tail_ptr          <= tail_m2;
                end else if (can_walk_1) begin
                    ent_valid[idx_m1] <= 1'b0;
                    tail_ptr          <= tail_m1;
                end
            end else begin
                // normal operation: retire at head, allocate at tail
                if (!squash_valid) begin
                    // normal commit/retire
                    if (num_retire >= 2'd1) begin
                        ent_valid[head_ptr[3:0]] <= 1'b0;
                    end
                    if (num_retire == 2'd2) begin
                        ent_valid[head_ptr[3:0] + 4'd1] <= 1'b0;
                    end
                    head_ptr <= head_ptr + {3'd0, num_retire};

                    // dispatch and allocate
                    if (num_alloc >= 2'd1) begin
                        ent_valid[alloc_idx_a]       <= 1'b1;
                        ent_done[alloc_idx_a]        <= 1'b0;
                        ent_has_rd[alloc_idx_a]      <= alloc_has_rd_a;
                        ent_rd[alloc_idx_a]          <= alloc_rd_a;
                        ent_new_rd_preg[alloc_idx_a] <= alloc_new_rd_preg_a;
                        ent_old_rd_preg[alloc_idx_a] <= alloc_old_rd_preg_a;
                        ent_is_store[alloc_idx_a]    <= alloc_is_store_a;
                        ent_is_branch[alloc_idx_a]   <= alloc_is_branch_a;
                        ent_exception[alloc_idx_a]   <= 1'b0;
                        ent_exc_code[alloc_idx_a]    <= 4'd0;
                    end
                    if (num_alloc == 2'd2) begin
                        ent_valid[alloc_idx_b]       <= 1'b1;
                        ent_done[alloc_idx_b]        <= 1'b0;
                        ent_has_rd[alloc_idx_b]      <= alloc_has_rd_b;
                        ent_rd[alloc_idx_b]          <= alloc_rd_b;
                        ent_new_rd_preg[alloc_idx_b] <= alloc_new_rd_preg_b;
                        ent_old_rd_preg[alloc_idx_b] <= alloc_old_rd_preg_b;
                        ent_is_store[alloc_idx_b]    <= alloc_is_store_b;
                        ent_is_branch[alloc_idx_b]   <= alloc_is_branch_b;
                        ent_exception[alloc_idx_b]   <= 1'b0;
                        ent_exc_code[alloc_idx_b]    <= 4'd0;
                    end
                    tail_ptr <= tail_ptr + {3'd0, num_alloc};
                end
            end
        end
    end

endmodule
