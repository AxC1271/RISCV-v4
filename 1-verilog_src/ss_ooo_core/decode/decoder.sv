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
    output logic [4:0]  alu_op,
    output logic        use_imm,
    output logic        is_muldiv,
    output logic        is_load,
    output logic        is_store,
    output logic        is_jal,
    output logic        is_jalr,
    output logic        is_lui,
    output logic        is_auipc,
    output logic [2:0]  funct3,
    output logic        illegal_instr
);

    // alu_op encoding (5-bit):
    // RV32I:  0: ADD, 1: SUB, 2: SLL, 3: SLT, 4: SLTU,
    //         5: XOR, 6: SRL, 7: SRA, 8: OR,  9: AND
    // RV32M: 10: MUL, 11: MULH, 12: MULHSU, 13: MULHU,
    //        14: DIV, 15: DIVU, 16: REM,    17: REMU

    // register fields
    always_comb begin
        rs1 = instr[19:15];
        rs2 = instr[24:20];
        rd  = instr[11:7];
    end

    // sign-extended immediate generation
    always_comb begin
        case (instr[6:0])
            // I-type: ALU imm, loads, JALR
            7'b0010011,
            7'b0000011,
            7'b1100111: imm = {{20{instr[31]}}, instr[31:20]};

            // S-type: stores
            7'b0100011: imm = {{20{instr[31]}}, instr[31:25], instr[11:7]};

            // B-type: branches
            7'b1100011: imm = {{19{instr[31]}}, instr[31], instr[7], instr[30:25], instr[11:8], 1'b0};

            // U-type: LUI, AUIPC
            7'b0110111,
            7'b0010111: imm = {instr[31:12], 12'd0};

            // J-type: JAL
            7'b1101111: imm = {{11{instr[31]}}, instr[31], instr[19:12], instr[20], instr[30:21], 1'b0};

            default:    imm = 32'd0;
        endcase
    end

    // control flags and ALU / M-extension op
    always_comb begin
        has_rs1       = 1'b0;
        has_rs2       = 1'b0;
        has_rd        = 1'b0;
        is_branch     = 1'b0;

        alu_op        = 5'd0;
        use_imm       = 1'b0;
        is_muldiv     = 1'b0;
        is_load       = 1'b0;
        is_store      = 1'b0;
        is_jal        = 1'b0;
        is_jalr       = 1'b0;
        is_lui        = 1'b0;
        is_auipc      = 1'b0;
        funct3        = instr[14:12];
        illegal_instr = 1'b0;

        case (instr[6:0])
            7'b0110011: begin // R-type (RV32I & RV32M)
                has_rs1 = 1'b1;
                has_rs2 = 1'b1;
                has_rd  = 1'b1;

                if (instr[31:25] == 7'b0000001) begin
                    // RV32M extension
                    is_muldiv = 1'b1;
                    case (instr[14:12])
                        3'b000: alu_op = 5'd10; // MUL
                        3'b001: alu_op = 5'd11; // MULH
                        3'b010: alu_op = 5'd12; // MULHSU
                        3'b011: alu_op = 5'd13; // MULHU
                        3'b100: alu_op = 5'd14; // DIV
                        3'b101: alu_op = 5'd15; // DIVU
                        3'b110: alu_op = 5'd16; // REM
                        3'b111: alu_op = 5'd17; // REMU
                    endcase
                end else if (instr[31:25] == 7'b0000000 || instr[31:25] == 7'b0100000) begin
                    // RV32I base R-type
                    case (instr[14:12])
                        3'b000: alu_op = instr[30] ? 5'd1 : 5'd0; // SUB : ADD
                        3'b001: alu_op = 5'd2;                    // SLL
                        3'b010: alu_op = 5'd3;                    // SLT
                        3'b011: alu_op = 5'd4;                    // SLTU
                        3'b100: alu_op = 5'd5;                    // XOR
                        3'b101: alu_op = instr[30] ? 5'd7 : 5'd6; // SRA : SRL
                        3'b110: alu_op = 5'd8;                    // OR
                        3'b111: alu_op = 5'd9;                    // AND
                    endcase
                end else begin
                    illegal_instr = 1'b1;
                end
            end

            7'b0010011: begin // I-type ALU
                has_rs1 = 1'b1;
                has_rd  = 1'b1;
                use_imm = 1'b1;
                case (instr[14:12])
                    3'b000: alu_op = 5'd0;                    // ADDI
                    3'b001: alu_op = 5'd2;                    // SLLI
                    3'b010: alu_op = 5'd3;                    // SLTI
                    3'b011: alu_op = 5'd4;                    // SLTIU
                    3'b100: alu_op = 5'd5;                    // XORI
                    3'b101: alu_op = instr[30] ? 5'd7 : 5'd6; // SRAI : SRLI
                    3'b110: alu_op = 5'd8;                    // ORI
                    3'b111: alu_op = 5'd9;                    // ANDI
                endcase
            end

            7'b0000011: begin // I-type Load (LB, LH, LW, LBU, LHU)
                has_rs1 = 1'b1;
                has_rd  = 1'b1;
                use_imm = 1'b1;
                is_load = 1'b1;
            end

            7'b0100011: begin // S-type Store (SB, SH, SW)
                has_rs1  = 1'b1;
                has_rs2  = 1'b1;
                use_imm  = 1'b1;
                is_store = 1'b1;
            end

            7'b1100011: begin // B-type Branch (BEQ, BNE, BLT, BGE, BLTU, BGEU)
                has_rs1   = 1'b1;
                has_rs2   = 1'b1;
                is_branch = 1'b1;
            end

            7'b1101111: begin // J-type (JAL)
                has_rd  = 1'b1;
                use_imm = 1'b1;
                is_jal  = 1'b1;
            end

            7'b1100111: begin // I-type (JALR) — predicted target, so needs a checkpoint
                has_rs1   = 1'b1;
                has_rd    = 1'b1;
                use_imm   = 1'b1;
                is_jalr   = 1'b1;
                is_branch = 1'b1;
            end

            7'b0110111: begin // U-type (LUI)
                has_rd  = 1'b1;
                use_imm = 1'b1;
                is_lui  = 1'b1;
            end

            7'b0010111: begin // U-type (AUIPC)
                has_rd   = 1'b1;
                use_imm  = 1'b1;
                is_auipc = 1'b1;
            end

            default: begin
                illegal_instr = 1'b1;
            end
        endcase
    end

endmodule
