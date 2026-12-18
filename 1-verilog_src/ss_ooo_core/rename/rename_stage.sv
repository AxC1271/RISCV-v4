module rename_stage (
    input  logic clk,
    input  logic rst_n,

    // from decode (upstream)
    input  logic       valid_a, valid_b,
    input  logic [4:0] rs1_a, rs2_a, rd_a,
    input  logic [4:0] rs1_b, rs2_b, rd_b,
    input  logic       has_rd_a, has_rd_b,
    input  logic       is_branch_a, is_branch_b,

    // backpressure from dispatch (reorder buffer or issue queue full)
    input  logic       downstream_stall,

    // to dispatch / reorder buffer / issue (downstream)
    output logic       out_valid_a, out_valid_b,
    output logic [5:0] preg1_a, preg2_a, new_rd_preg_a, old_rd_preg_a,
    output logic [5:0] preg1_b, preg2_b, new_rd_preg_b, old_rd_preg_b,
    output logic [1:0] out_ckpt_id,
    output logic       rename_stall,
    output logic       split_branch_b,

    // from reorder buffer: committed stale pregs to free
    input  logic [1:0] rob_free_valid,
    input  logic [5:0] rob_preg0,
    input  logic [5:0] rob_preg1,

    // from reorder buffer: squashed wrong-path pregs on misprediction
    input  logic [1:0] rob_squash_valid,
    input  logic [5:0] rob_squash_preg0,
    input  logic [5:0] rob_squash_preg1,
    output logic       rec_buf_full,

    // from execute: branch misprediction restore
    input  logic       ckpt_restore,
    input  logic [1:0] ckpt_restore_id
);


    srat spec_rat (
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

        .we(),
        .new_rd_preg_a(new_rd_preg_a),
        .new_rd_preg_b(new_rd_preg_b),

        .ckpt_save(),
        .ckpt_save_id(),
        .ckpt_restore(ckpt_restore),
        .ckpt_restore_id(ckpt_restore_id)
    );

    free_list fl (
        .clk(clk),
        .rst_n(rst_n),
        
        .alloc_req(),
        .alloc_ready(),
        
        .alloc_preg0(),
        .alloc_preg1(),

        .rob_free_valid(),
        .rob_preg0(),
        .rob_preg1(),

        .rec_free_valid(),
        .rec_preg0(),
        .rec_preg1()
    );

    recovery_buffer rec_buf (
        .clk(clk),
        .rst_n(rst_n),

        .push_valid(),
        .push_preg0(),
        .push_preg1(),
        .full(),

        .rec_free_valid(),
        .rec_preg0(),
        .rec_preg1()
    );

endmodule