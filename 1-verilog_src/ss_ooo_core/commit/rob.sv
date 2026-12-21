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

	always_ff @(posedge clk or negedge rst_n) begin
	end

endmodule
