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
    // either rob is full or squashing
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

    typedef struct packed {
        logic       valid;
        logic       done;
        logic       has_rd;
        logic [4:0] rd;
        logic [5:0] new_rd_preg;
        logic [5:0] old_rd_preg;
        logic       is_store;
        logic       is_branch;
        logic       exception;
        logic [3:0] exc_code;
    } rob_entry_t;
    
    rob_entry_t entries [15:0];    

    logic [4:0] head_ptr, tail_ptr;
    logic [3:0] squash_target_idx;

    // internal status & pointer math
    logic [4:0] used_entries;
    logic [4:0] free_entries;
    logic       is_full_raw;
    logic       is_empty_raw;

    // 2-wide walkback helper signals
    logic [4:0] tail_m1, tail_m2;
    logic [3:0] idx_m1, idx_m2;
    logic       can_walk_1, can_walk_2;
    logic       squash_done;

    function automatic rob_entry_t insert_entry (
        input  logic       has_rd,
        input  logic [4:0] rd,
        input  logic [5:0] new_rd_preg,
        input  logic [5:0] old_rd_preg,
        input  logic       is_store,
        input  logic       is_branch
    );
        rob_entry_t e;
        e.valid        = 1'b1;
        e.done         = 1'b0;
        e.has_rd       = has_rd;
        e.rd           = rd;
        e.new_rd_preg  = new_rd_preg;
        e.old_rd_preg  = old_rd_preg;
        e.is_store     = is_store;
        e.is_branch    = is_branch;
        e.exception    = 1'b0;
        e.exc_code     = 4'd0;
        return e;
    endfunction


    always_comb begin
        // occupancy calculation using wrap-bit pointers
        used_entries = tail_ptr - head_ptr;
        free_entries = 5'd16 - used_entries;
        is_full_raw  = (used_entries == 5'd16);
        is_empty_raw = (used_entries == 5'd0);

        // allocation availability (block allocation during squash or flush trigger)
        rob_full    = is_full_raw || (curr_state == SQUASHING) || squash_valid;
        can_alloc_1 = (free_entries >= 5'd1) && (curr_state == NORMAL) && !squash_valid;

        alloc_idx_a = tail_ptr[3:0];
        alloc_idx_b = tail_ptr[3:0] + 4'd1;

        // commit / head readouts (2-wide)
        head_valid[0]      = (curr_state == NORMAL) && entries[head_ptr[3:0]].valid;
        head_done[0]       = entries[head_ptr[3:0]].done;
        head_has_rd[0]     = entries[head_ptr[3:0]].has_rd;
        head_rd_a          = entries[head_ptr[3:0]].rd;
        head_new_rd_preg_a = entries[head_ptr[3:0]].new_rd_preg;
        head_old_rd_preg_a = entries[head_ptr[3:0]].old_rd_preg;
        head_is_store[0]   = entries[head_ptr[3:0]].is_store;
        head_exc[0]        = entries[head_ptr[3:0]].exception;
        head_exc_code_a    = entries[head_ptr[3:0]].exc_code;

        head_valid[1]      = (curr_state == NORMAL) && (used_entries >= 5'd2) && entries[head_ptr[3:0] + 4'd1].valid;
        head_done[1]       = entries[head_ptr[3:0] + 4'd1].done;
        head_has_rd[1]     = entries[head_ptr[3:0] + 4'd1].has_rd;
        head_rd_b          = entries[head_ptr[3:0] + 4'd1].rd;
        head_new_rd_preg_b = entries[head_ptr[3:0] + 4'd1].new_rd_preg;
        head_old_rd_preg_b = entries[head_ptr[3:0] + 4'd1].old_rd_preg;
        head_is_store[1]   = entries[head_ptr[3:0] + 4'd1].is_store;
        head_exc[1]        = entries[head_ptr[3:0] + 4'd1].exception;
        head_exc_code_b    = entries[head_ptr[3:0] + 4'd1].exc_code;

        // 2-wide tail walkback calculation for SQUASHING state
        // squash_rob_idx is the mispredicted branch itself (which stays valid)
        // we walk tail_ptr back until tail_ptr[3:0] == squash_rob_idx + 4'd1
        tail_m1 = tail_ptr - 5'd1;
        tail_m2 = tail_ptr - 5'd2;
        idx_m1  = tail_m1[3:0];
        idx_m2  = tail_m2[3:0];

        can_walk_1  = (curr_state == SQUASHING) && !is_empty_raw && (idx_m1 != squash_target_idx);
        can_walk_2  = can_walk_1 && (used_entries >= 5'd2) && (idx_m2 != squash_target_idx);
        squash_done = (curr_state == SQUASHING) && (!can_walk_1);

        // push speculative new_rd_pregs back to free list / recovery buffer as we walk backwards
        rec_push_valid = 2'b00;
        rec_push_preg0 = 6'd0;
        rec_push_preg1 = 6'd0;

        if (can_walk_1) begin
            rec_push_valid[0] = entries[idx_m1].valid && entries[idx_m1].has_rd;
            rec_push_preg0    = entries[idx_m1].new_rd_preg;
        end
        if (can_walk_2) begin
            rec_push_valid[1] = entries[idx_m2].valid && entries[idx_m2].has_rd;
            rec_push_preg1    = entries[idx_m2].new_rd_preg;
        end
    end

    // just handle state machine here
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) curr_state <= NORMAL;
        else        curr_state <= next_state;
    end

    // simple combinational block to determine next state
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
        // retire_en[0] = retire 1, retire_en == 2'b11 = retire 2
        if (retire_en == 2'b11)      num_retire = 2'd2;
        else if (retire_en[0])       num_retire = 2'd1;
        else                         num_retire = 2'd0;

        // alloc_valid[0] = alloc 1, alloc_valid == 2'b11 = alloc 2
        if (alloc_valid == 2'b11)    num_alloc = 2'd2;
        else if (alloc_valid[0])     num_alloc = 2'd1;
        else                         num_alloc = 2'd0;
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (int i = 0; i < 16; i++) begin
                entries[i].valid <= 1'b0;
            end
            head_ptr          <= 5'd0;
            tail_ptr          <= 5'd0;
            squash_target_idx <= 4'd0;
        end else begin
            // i wanna latch squash target on mispredict trigger
            if (curr_state == NORMAL && squash_valid) begin
                squash_target_idx <= squash_rob_idx;
            end

            // 2. writeback (common data bus or lsu)
            if (wb_valid[0] && entries[wb_rob_idx_a].valid) begin
                entries[wb_rob_idx_a].done      <= 1'b1;
                entries[wb_rob_idx_a].exception <= wb_exc_a;
                entries[wb_rob_idx_a].exc_code  <= wb_exc_code_a;
            end
            if (wb_valid[1] && entries[wb_rob_idx_b].valid) begin
                entries[wb_rob_idx_b].done      <= 1'b1;
                entries[wb_rob_idx_b].exception <= wb_exc_b;
                entries[wb_rob_idx_b].exc_code  <= wb_exc_code_b;
            end

            if (curr_state == SQUASHING) begin
                // here i'd walk backwards on the tail 2 entries/cycle 
                // until reaching squash_target_idx
                if (can_walk_2) begin
                    entries[idx_m1].valid <= 1'b0;
                    entries[idx_m2].valid <= 1'b0;
                    tail_ptr              <= tail_m2;
                end else if (can_walk_1) begin
                    entries[idx_m1].valid <= 1'b0;
                    tail_ptr              <= tail_m1;
                end
            end else begin
                // normal operation: retire at head, allocate at tail
                if (!squash_valid) begin
                    // normal commit/retire
                    if (num_retire >= 2'd1) begin
                        entries[head_ptr[3:0]].valid <= 1'b0;
                    end
                    if (num_retire == 2'd2) begin
                        entries[head_ptr[3:0] + 4'd1].valid <= 1'b0;
                    end
                    head_ptr <= head_ptr + {3'd0, num_retire};

                    // dispatch and allocate
                    if (num_alloc >= 2'd1) begin
                        entries[alloc_idx_a] <= insert_entry(
                            alloc_has_rd_a, alloc_rd_a,
                            alloc_new_rd_preg_a, alloc_old_rd_preg_a,
                            alloc_is_store_a, alloc_is_branch_a
                        );
                    end
                    if (num_alloc == 2'd2) begin
                        entries[alloc_idx_b] <= insert_entry(
                            alloc_has_rd_b, alloc_rd_b,
                            alloc_new_rd_preg_b, alloc_old_rd_preg_b,
                            alloc_is_store_b, alloc_is_branch_b
                        );
                    end
                    tail_ptr <= tail_ptr + {3'd0, num_alloc};
                end
            end
        end
    end

endmodule