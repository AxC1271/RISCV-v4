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
    output logic rob_full, 
    output logic can_alloc_1,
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

    // normal commit/flush states
    rob_state_t curr_state, next_state;

    // fifo structures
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

    // head moves +1 on commit, tail moves +1 on new entries
    logic [4:0] head_ptr, tail_ptr;

    // define helper function to insert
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

    // handle combinational assignments here
    always_comb begin
        rob_full = ({~tail_ptr[4], tail_ptr[3:0]} == head_ptr);
    end

    // handle state machine here
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) curr_state <= NORMAL;
        else        curr_state <= next_state;
    end

    always_comb begin
        next_state = curr_state; // default: hold current state
        case (curr_state)
            NORMAL: begin
                if (squash_valid) begin
                    next_state = SQUASHING;
                end
            end
            SQUASHING: begin
                // only exit once we finish walking back to squash_target
                if (squash_done) begin
                    next_state = NORMAL;
                end
            end
            default: next_state = NORMAL;
        endcase
    end

    // handle entry management
	always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (int i = 0; i < 16; i++) begin
                entries[i].valid <= 1'b0;
                head_ptr         <= 5'd0;
                tail_ptr         <= 5'd0;
            end else if (curr_state == SQUASHING) begin 
                // squashing takes priority over normal operations
                
            end else begin
                case (we)
                    
                endcase
            end
        end
	end

endmodule
