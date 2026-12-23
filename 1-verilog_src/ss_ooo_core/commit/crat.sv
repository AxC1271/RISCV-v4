module crat (
    input  logic clk,
    input  logic rst_n,

    input  logic [4:0] rd_a,
    input  logic [4:0] rd_b,

    input  logic [1:0] we,
    input  logic [5:0] new_rd_preg_a,
    input  logic [5:0] new_rd_preg_b,

    // restore rat on exception or interrupt
    output logic [31:0][5:0] crat_out
);

    logic [5:0] crat [31:0];

    always_comb begin
        for (int i = 0; i < 32; i++) begin
            crat_out[i] = crat[i];
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (int i = 0; i < 32; i++) begin
                crat[i] <= i[5:0];
            end
        end else begin
            if (we[0] && (rd_a != 5'd0)) crat[rd_a] <= new_rd_preg_a;
            if (we[1] && (rd_b != 5'd0)) crat[rd_b] <= new_rd_preg_b;
        end
    end

endmodule