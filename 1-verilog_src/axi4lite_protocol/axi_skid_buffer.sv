module axi_skid_buffer # (
    parameter WIDTH = 32
)(
    input  logic clk,
    input  logic rst_n,

    input  logic             s_valid,
    output logic             s_ready,
    input  logic [WIDTH-1:0] s_data,

    output logic m_valid,
    input  logic m_ready,
    output logic [WIDTH-1:0] m_data
);

    logic [WIDTH-1:0] buffer [0:1];
    logic [1:0] head_ptr, tail_ptr;
    logic full, empty;

    // derive empty/full conditions
    always_comb begin
        empty = (head_ptr == tail_ptr);
        full  = {~head_ptr[1], head_ptr[0]} == tail_ptr;

        s_ready = !full;
        m_valid = !empty;

        m_data = buffer[head_ptr[0]];
    end

    // update the head/tail pointers here
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            head_ptr <= 2'b0;
            tail_ptr <= 2'b0;
        end else begin
            if (s_valid && s_ready) tail_ptr <= tail_ptr + 1'd1;
            if (m_valid && m_ready) head_ptr <= head_ptr + 1'd1;
        end
    end

    // handle the buffer update here
    always_ff @(posedge clk) begin
        if (s_valid && s_ready) buffer[tail_ptr[0]] <= s_data;
    end
endmodule