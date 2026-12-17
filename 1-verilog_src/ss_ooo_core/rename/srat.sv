module srat (
    input  logic clk,
    input  logic rst_n,

    input  logic [4:0] rs1_a,
    input  logic [4:0] rs2_a,
    input  logic [4:0] rd_a,
    input  logic [4:0] rs1_b,
    input  logic [4:0] rs2_b,
    input  logic [4:0] rd_b,

    output logic [5:0] preg1_a,
    output logic [5:0] preg2_a,
    output logic [5:0] preg1_b,
    output logic [5:0] preg2_b,

    output logic [5:0] old_rd_preg_a,
    output logic [5:0] old_rd_preg_b,

    input  logic [1:0] we,
    input  logic [5:0] new_rd_preg_a,
    input  logic [5:0] new_rd_preg_b,

    input  logic       ckpt_save,
    input  logic [1:0] ckpt_save_id,
    input  logic       ckpt_restore,
    input  logic [1:0] ckpt_restore_id
);

    logic [5:0] srat [31:0];
    logic [5:0] ckpt [3:0][31:0];

    always_comb begin
        preg1_a = srat[rs1_a];
        preg2_a = srat[rs2_a];
        preg1_b = srat[rs1_b];
        preg2_b = srat[rs2_b];

        old_rd_preg_a = srat[rd_a];
        old_rd_preg_b = srat[rd_b];
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
        
        end else begin
        
        end
    end

endmodule