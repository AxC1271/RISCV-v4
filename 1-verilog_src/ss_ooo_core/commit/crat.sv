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


endmodule