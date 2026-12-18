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

    always_ff begin
        rs1 = 5'd0;
        rs2 = 5'd0;
        rd  = 5'd0;

        has_rs1   = 1'b0;
        has_rs2   = 1'b0;
        has_rd    = 1'b0;
        is_branch = 1'b0;

        imm           = 32'd0;
        alu_op        = 4'd0;
        use_imm       = 1'b0;
        is_load       = 1'b0;
        is_store      = 1'b0;
        is_jal        = 1'b0;
        is_jalr       = 1'b0;
        is_lui        = 1'b0;
        is_auipc      = 1'b0;
        funct3        = 3'd0;
        illegal_instr = 1'b0;



        case (instr[6:0])
            7'b0110011: begin // R-type

            end

            7'b0010011: begin // I-type ALU

            end

            7'b0000011: begin // I-type Load

            end

            7'b0100011: begin // S-type Store

            end

            7'b1100011: begin // B-type Branch

            end

            7'b1101111: begin // J-type (JAL)

            end

            7'b1100111: begin // I-type (JALR)

            end

            7'b0110111: begin // U-type (LUI)

            end

            7'b0010111: begin // U-type (AUIPC)
                
            end

            default: begin // illegal instruction
                illegal_instr = 1'b1;
            end
        endcase
    end

endmodule