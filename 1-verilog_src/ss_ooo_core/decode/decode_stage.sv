module decode_stage (
    input  logic        clk,
    input  logic        rst_n,

    // pipeline control
    input  logic        stall, // hold outputs (e.g., rename_stall)
    input  logic        flush, // clear outputs on mispredict / trap

    // from fetch
    input  logic        in_valid_0,
    input  logic        in_valid_1,
    input  logic [31:0] instr0,
    input  logic [31:0] instr1,

    // lane 0 (registered outputs to rename / issue)
    output logic        valid_0,
    output logic [4:0]  rs1_0,
    output logic [4:0]  rs2_0,
    output logic [4:0]  rd_0,
    output logic        has_rs1_0,
    output logic        has_rs2_0,
    output logic        has_rd_0,
    output logic        is_branch_0,
    output logic [31:0] imm_0,
    output logic [4:0]  alu_op_0,
    output logic        use_imm_0,
    output logic        is_muldiv_0,
    output logic        is_load_0,
    output logic        is_store_0,
    output logic        is_jal_0,
    output logic        is_jalr_0,
    output logic        is_lui_0,
    output logic        is_auipc_0,
    output logic [2:0]  funct3_0,
    output logic        illegal_instr_0,

    // lane 1 (registered outputs to rename / issue)
    output logic        valid_1,
    output logic [4:0]  rs1_1,
    output logic [4:0]  rs2_1,
    output logic [4:0]  rd_1,
    output logic        has_rs1_1,
    output logic        has_rs2_1,
    output logic        has_rd_1,
    output logic        is_branch_1,
    output logic [31:0] imm_1,
    output logic [4:0]  alu_op_1,
    output logic        use_imm_1,
    output logic        is_muldiv_1,
    output logic        is_load_1,
    output logic        is_store_1,
    output logic        is_jal_1,
    output logic        is_jalr_1,
    output logic        is_lui_1,
    output logic        is_auipc_1,
    output logic [2:0]  funct3_1,
    output logic        illegal_instr_1
);

    // combinational decode outputs (_d = d-input to pipeline flops)
    logic [4:0]  rs1_0_d, rs2_0_d, rd_0_d;
    logic        has_rs1_0_d, has_rs2_0_d, has_rd_0_d, is_branch_0_d;
    logic [31:0] imm_0_d;
    logic [4:0]  alu_op_0_d;
    logic        use_imm_0_d, is_muldiv_0_d, is_load_0_d, is_store_0_d;
    logic        is_jal_0_d, is_jalr_0_d, is_lui_0_d, is_auipc_0_d;
    logic [2:0]  funct3_0_d;
    logic        illegal_instr_0_d;

    logic [4:0]  rs1_1_d, rs2_1_d, rd_1_d;
    logic        has_rs1_1_d, has_rs2_1_d, has_rd_1_d, is_branch_1_d;
    logic [31:0] imm_1_d;
    logic [4:0]  alu_op_1_d;
    logic        use_imm_1_d, is_muldiv_1_d, is_load_1_d, is_store_1_d;
    logic        is_jal_1_d, is_jalr_1_d, is_lui_1_d, is_auipc_1_d;
    logic [2:0]  funct3_1_d;
    logic        illegal_instr_1_d;

    decoder lane0 (
        .instr         (instr0),
        .rs1           (rs1_0_d),
        .rs2           (rs2_0_d),
        .rd            (rd_0_d),
        .has_rs1       (has_rs1_0_d),
        .has_rs2       (has_rs2_0_d),
        .has_rd        (has_rd_0_d),
        .is_branch     (is_branch_0_d),
        .imm           (imm_0_d),
        .alu_op        (alu_op_0_d),
        .use_imm       (use_imm_0_d),
        .is_muldiv     (is_muldiv_0_d),
        .is_load       (is_load_0_d),
        .is_store      (is_store_0_d),
        .is_jal        (is_jal_0_d),
        .is_jalr       (is_jalr_0_d),
        .is_lui        (is_lui_0_d),
        .is_auipc      (is_auipc_0_d),
        .funct3        (funct3_0_d),
        .illegal_instr (illegal_instr_0_d)
    );

    decoder lane1 (
        .instr         (instr1),
        .rs1           (rs1_1_d),
        .rs2           (rs2_1_d),
        .rd            (rd_1_d),
        .has_rs1       (has_rs1_1_d),
        .has_rs2       (has_rs2_1_d),
        .has_rd        (has_rd_1_d),
        .is_branch     (is_branch_1_d),
        .imm           (imm_1_d),
        .alu_op        (alu_op_1_d),
        .use_imm       (use_imm_1_d),
        .is_muldiv     (is_muldiv_1_d),
        .is_load       (is_load_1_d),
        .is_store      (is_store_1_d),
        .is_jal        (is_jal_1_d),
        .is_jalr       (is_jalr_1_d),
        .is_lui        (is_lui_1_d),
        .is_auipc      (is_auipc_1_d),
        .funct3        (funct3_1_d),
        .illegal_instr (illegal_instr_1_d)
    );

    // decode/rename pipeline register
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n || flush) begin
            valid_0         <= 1'b0;
            rs1_0           <= 5'd0;
            rs2_0           <= 5'd0;
            rd_0            <= 5'd0;
            has_rs1_0       <= 1'b0;
            has_rs2_0       <= 1'b0;
            has_rd_0        <= 1'b0;
            is_branch_0     <= 1'b0;
            imm_0           <= 32'd0;
            alu_op_0        <= 5'd0;
            use_imm_0       <= 1'b0;
            is_muldiv_0     <= 1'b0;
            is_load_0       <= 1'b0;
            is_store_0      <= 1'b0;
            is_jal_0        <= 1'b0;
            is_jalr_0       <= 1'b0;
            is_lui_0        <= 1'b0;
            is_auipc_0      <= 1'b0;
            funct3_0        <= 3'd0;
            illegal_instr_0 <= 1'b0;

            valid_1         <= 1'b0;
            rs1_1           <= 5'd0;
            rs2_1           <= 5'd0;
            rd_1            <= 5'd0;
            has_rs1_1       <= 1'b0;
            has_rs2_1       <= 1'b0;
            has_rd_1        <= 1'b0;
            is_branch_1     <= 1'b0;
            imm_1           <= 32'd0;
            alu_op_1        <= 5'd0;
            use_imm_1       <= 1'b0;
            is_muldiv_1     <= 1'b0;
            is_load_1       <= 1'b0;
            is_store_1      <= 1'b0;
            is_jal_1        <= 1'b0;
            is_jalr_1       <= 1'b0;
            is_lui_1        <= 1'b0;
            is_auipc_1      <= 1'b0;
            funct3_1        <= 3'd0;
            illegal_instr_1 <= 1'b0;
        end else if (!stall) begin
            valid_0         <= in_valid_0;
            rs1_0           <= rs1_0_d;
            rs2_0           <= rs2_0_d;
            rd_0            <= rd_0_d;
            has_rs1_0       <= has_rs1_0_d;
            has_rs2_0       <= has_rs2_0_d;
            has_rd_0        <= has_rd_0_d;
            is_branch_0     <= is_branch_0_d;
            imm_0           <= imm_0_d;
            alu_op_0        <= alu_op_0_d;
            use_imm_0       <= use_imm_0_d;
            is_muldiv_0     <= is_muldiv_0_d;
            is_load_0       <= is_load_0_d;
            is_store_0      <= is_store_0_d;
            is_jal_0        <= is_jal_0_d;
            is_jalr_0       <= is_jalr_0_d;
            is_lui_0        <= is_lui_0_d;
            is_auipc_0      <= is_auipc_0_d;
            funct3_0        <= funct3_0_d;
            illegal_instr_0 <= illegal_instr_0_d;

            valid_1         <= in_valid_1;
            rs1_1           <= rs1_1_d;
            rs2_1           <= rs2_1_d;
            rd_1            <= rd_1_d;
            has_rs1_1       <= has_rs1_1_d;
            has_rs2_1       <= has_rs2_1_d;
            has_rd_1        <= has_rd_1_d;
            is_branch_1     <= is_branch_1_d;
            imm_1           <= imm_1_d;
            alu_op_1        <= alu_op_1_d;
            use_imm_1       <= use_imm_1_d;
            is_muldiv_1     <= is_muldiv_1_d;
            is_load_1       <= is_load_1_d;
            is_store_1      <= is_store_1_d;
            is_jal_1        <= is_jal_1_d;
            is_jalr_1       <= is_jalr_1_d;
            is_lui_1        <= is_lui_1_d;
            is_auipc_1      <= is_auipc_1_d;
            funct3_1        <= funct3_1_d;
            illegal_instr_1 <= illegal_instr_1_d;
        end
    end

endmodule
