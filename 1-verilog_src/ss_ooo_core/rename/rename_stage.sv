module rename_stage (
    input  logic clk,
    input  logic rst_n,

    // from decode (upstream)
    input  logic       valid_a, valid_b,
    input  logic [4:0] rs1_a, rs2_a, rd_a,
    input  logic [4:0] rs1_b, rs2_b, rd_b,
    input  logic       has_rd_a, has_rd_b,
    input  logic       is_branch_a, is_branch_b,

    // backpressure from dispatch, either reorder buffer or issue queue full
    input  logic       downstream_stall,

    // To dispatch/reorder buffer/issue queue (downstream)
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

    logic [5:0] srat_preg1_a, srat_preg2_a;
    logic [5:0] srat_preg1_b, srat_preg2_b;
    logic [5:0] srat_old_rd_preg_a, srat_old_rd_preg_b;

    logic [1:0] alloc_req;
    logic       alloc_ready;
    logic [5:0] fl_alloc_preg0, fl_alloc_preg1;

    logic [1:0] rec_free_valid;
    logic [5:0] rec_preg0, rec_preg1;

    logic [1:0] srat_we;
    logic       need_rd_a, need_rd_b;
    logic       fire_a, fire_b;

    logic [1:0] ckpt_ptr;
    logic       ckpt_save;


    // I want to keep srat.sv simple: if a branch sits in lane b behind a valid lane a,
    // hold lane b for the next cycle so it gets a clean checkpoint snapshot
    assign split_branch_b = valid_a && valid_b && is_branch_b;

    assign need_rd_a = valid_a && has_rd_a && (rd_a != 5'd0);
    assign need_rd_b = valid_b && !split_branch_b && has_rd_b && (rd_b != 5'd0);

    // only request physical registers when the bundle isn't stalled by
    // downstream or being overridden by a misprediction restore
    always_comb begin
        if (downstream_stall || ckpt_restore) begin
            alloc_req = 2'b00;
        end else begin
            alloc_req = {need_rd_b, need_rd_a};
        end
    end

    assign rename_stall = (valid_a || valid_b) && (!alloc_ready || downstream_stall || ckpt_restore);

    assign fire_a = valid_a && alloc_ready && !downstream_stall && !ckpt_restore;
    assign fire_b = valid_b && !split_branch_b && alloc_ready && !downstream_stall && !ckpt_restore;

    assign out_valid_a = fire_a;
    assign out_valid_b = fire_b;

    assign srat_we = {fire_b && need_rd_b, fire_a && need_rd_a};

    // use 2-bit round-robin arbiter to determine allocation
    assign ckpt_save   = fire_a && is_branch_a;
    assign out_ckpt_id = ckpt_ptr;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ckpt_ptr <= 2'd0;
        end else if (ckpt_save) begin
            ckpt_ptr <= ckpt_ptr + 2'd1;
        end
    end

    // physical register assignment & intra-bundle raw/waw bypass

    assign new_rd_preg_a = need_rd_a ? fl_alloc_preg0 : 6'd0;
    assign new_rd_preg_b = need_rd_b ? fl_alloc_preg1 : 6'd0;

    // lane a sees the clean registered spec_rat outputs
    assign preg1_a       = srat_preg1_a;
    assign preg2_a       = srat_preg2_a;
    assign old_rd_preg_a = srat_old_rd_preg_a;

    // lane b raw bypass: if lane a writes a non-x0 rd that lane b reads,
    // forward new_rd_preg_a instead of reading the stale SRAT entry
    assign preg1_b = (need_rd_a && (rs1_b == rd_a)) ? new_rd_preg_a : srat_preg1_b;
    assign preg2_b = (need_rd_a && (rs2_b == rd_a)) ? new_rd_preg_a : srat_preg2_b;

    // lane b waw bypass: if both lanes write the same non-x0 rd, lane b
    // overwrites lane a's newly allocated preg, not the old SRAT entry
    assign old_rd_preg_b = (need_rd_a && need_rd_b && (rd_b == rd_a))
                         ? new_rd_preg_a
                         : srat_old_rd_preg_b;

    srat spec_rat (
        .clk(clk),
        .rst_n(rst_n),
        .rs1_a(rs1_a),
        .rs2_a(rs2_a),
        .rd_a(rd_a),
        .rs1_b(rs1_b),
        .rs2_b(rs2_b),
        .rd_b(rd_b),
        .preg1_a(srat_preg1_a),
        .preg2_a(srat_preg2_a),
        .preg1_b(srat_preg1_b),
        .preg2_b(srat_preg2_b),
        .old_rd_preg_a(srat_old_rd_preg_a),
        .old_rd_preg_b(srat_old_rd_preg_b),
        .we(srat_we),
        .new_rd_preg_a(new_rd_preg_a),
        .new_rd_preg_b(new_rd_preg_b),
        .ckpt_save(ckpt_save),
        .ckpt_save_id(ckpt_ptr),
        .ckpt_restore(ckpt_restore),
        .ckpt_restore_id(ckpt_restore_id)
    );

    free_list free (
        .clk(clk),
        .rst_n(rst_n),
        .alloc_req(alloc_req),
        .alloc_ready(alloc_ready),
        .alloc_preg0(fl_alloc_preg0),
        .alloc_preg1(fl_alloc_preg1),
        .rob_free_valid(rob_free_valid),
        .rob_preg0(rob_preg0),
        .rob_preg1(rob_preg1),
        .rec_free_valid(rec_free_valid),
        .rec_preg0(rec_preg0),
        .rec_preg1(rec_preg1)
    );

    recovery_buffer recovery (
        .clk(clk),
        .rst_n(rst_n),
        .push_valid(rob_squash_valid),
        .push_preg0(rob_squash_preg0),
        .push_preg1(rob_squash_preg1),
        .full(rec_buf_full),
        .rec_free_valid(rec_free_valid),
        .rec_preg0(rec_preg0),
        .rec_preg1(rec_preg1)
    );

endmodule