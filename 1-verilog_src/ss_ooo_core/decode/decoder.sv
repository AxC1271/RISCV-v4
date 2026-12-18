module decoder (
    input  logic [31:0] instr,

    // to rename
    output logic [4:0]  rs1,
    output logic [4:0]  rs2,
    output logic [4:0]  rd,
    output logic        has_rs1,
    output logic        has_rs2,
    output logic        has_rd,
    output logic        is_branch,

    // to issue / execute / LSU
    output logic [31:0] imm,
    output logic [3:0]  alu_op,
    output logic        use_imm,
    output logic        is_load,
    output logic        is_store,
    output logic        is_jal,
    output logic        is_jalr,
    output logic        is_lui,
    output logic        is_auipc,
    output logic [2:0]  funct3,
    output logic        illegal_instr
);

endmodule