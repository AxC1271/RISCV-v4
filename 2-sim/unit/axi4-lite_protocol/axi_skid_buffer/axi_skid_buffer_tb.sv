module axi_skid_buffer_tb();

    logic clk, rst_n;
    logic s_valid, s_ready;
    logic m_valid, m_ready;

    logic [31:0] s_data, m_data;

    axi_skid_buffer dut (
        .clk(clk),
        .rst_n(rst_n),

        .s_valid(s_valid),
        .s_ready(s_ready),
        .s_data(s_data),

        .m_valid(m_valid),
        .m_ready(m_ready),
        .m_data(m_data)
    );
endmodule