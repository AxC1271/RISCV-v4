module free_list (
    input  logic clk,
    input  logic rst_n,

    input  logic [1:0] alloc_req,
    output logic       alloc_ready,

    output logic [5:0] alloc_preg0,
    output logic [5:0] alloc_preg1,

    // handle freed entries here
    input  logic [1:0] rob_free_valid,
    input  logic [5:0] rob_preg0,
    input  logic [5:0] rob_preg1,

    input  logic [1:0] rec_free_valid,
    input  logic [5:0] rec_preg0,
    input  logic [5:0] rec_preg1
);

    logic [47:0] bitmap;
    logic [5:0] first_idx, second_idx;

    // updating + allocation
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            // 0 means free, 1 means allocated
            bitmap     <= 48'd0; 
            
            // x0 stays off limits for renaming
            first_idx  <= 5'd1;
            second_idx <= 5'd2;
        end else begin
        
        end
    end

    // handle recovery
    always_ff @(posedge clk) begin
        
    end

endmodule