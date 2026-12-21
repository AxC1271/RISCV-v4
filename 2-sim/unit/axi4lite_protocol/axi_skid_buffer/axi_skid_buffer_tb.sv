`timescale 1ns / 1ps

module axi_skid_buffer_tb();
    logic clk, rst_n;
    logic s_valid, s_ready;
    logic m_valid, m_ready;

    logic [31:0] s_data, m_data;

    logic [31:0] expected_q [0:63];
    int wr_idx, rd_idx;
    int err_cnt;

    logic        prev_m_valid;
    logic [31:0] prev_m_data;
    logic        prev_m_ready;

    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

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

    always @(posedge clk) begin
        if (rst_n) begin
            if (prev_m_valid && !prev_m_ready) begin
                if (!m_valid) begin
                    $display("FAIL @ %0t: m_valid dropped while stalled", $time);
                    err_cnt = err_cnt + 1;
                end
                if (m_data !== prev_m_data) begin
                    $display("FAIL @ %0t: m_data changed while stalled (was %0h, now %0h)", $time, prev_m_data, m_data);
                    err_cnt = err_cnt + 1;
                end
            end

            if (s_valid && s_ready) begin
                expected_q[wr_idx] = s_data;
                wr_idx = wr_idx + 1;
            end

            if (m_valid && m_ready) begin
                if (m_data !== expected_q[rd_idx]) begin
                    $display("FAIL @ %0t: data mismatch (exp %0h, got %0h)", $time, expected_q[rd_idx], m_data);
                    err_cnt = err_cnt + 1;
                end
                rd_idx = rd_idx + 1;
            end
        end

        prev_m_valid <= m_valid;
        prev_m_data  <= m_data;
        prev_m_ready <= m_ready;
    end

    initial begin
        rst_n        = 0;
        s_valid      = 0;
        s_data       = 32'd0;
        m_ready      = 0;
        wr_idx       = 0;
        rd_idx       = 0;
        err_cnt      = 0;
        prev_m_valid = 0;
        prev_m_data  = 32'd0;
        prev_m_ready = 0;

        repeat (2) @(negedge clk);
        rst_n = 1;

        m_ready = 1;
        repeat (2) @(negedge clk);
        if (m_valid !== 1'b0) begin
            $display("FAIL @ %0t: m_valid high after reset with no input", $time);
            err_cnt = err_cnt + 1;
        end

        for (int i = 1; i <= 4; i++) begin
            s_valid = 1;
            s_data  = i * 10;
            m_ready = 1;
            @(negedge clk);
        end
        s_valid = 0;
        repeat (2) @(negedge clk);

        m_ready = 0;
        s_valid = 1;
        s_data  = 32'hAAAA_0001;
        @(negedge clk);

        s_data  = 32'hAAAA_0002;
        @(negedge clk);

        if (s_ready !== 1'b0) begin
            $display("FAIL @ %0t: s_ready should be 0 when full", $time);
            err_cnt = err_cnt + 1;
        end

        s_data = 32'hAAAA_0003;
        repeat (2) @(negedge clk);

        m_ready = 1;
        @(negedge clk);
        if (s_ready !== 1'b1) begin
            $display("FAIL @ %0t: s_ready should return to 1 after draining one beat", $time);
            err_cnt = err_cnt + 1;
        end
        @(negedge clk);
        s_valid = 0;
        repeat (2) @(negedge clk);

        for (int i = 0; i < 40; i++) begin
            s_valid = $urandom_range(0, 1);
            m_ready = $urandom_range(0, 1);
            if (!s_ready && prev_m_ready == 0) begin
                s_valid = s_valid;
            end
            s_data  = 32'h1000_0000 + i;
            @(negedge clk);
        end

        s_valid = 0;
        m_ready = 1;
        repeat (5) @(negedge clk);

        if (wr_idx !== rd_idx) begin
            $display("FAIL: count mismatch (pushed %0d, popped %0d)", wr_idx, rd_idx);
            err_cnt = err_cnt + 1;
        end

        if (err_cnt == 0) begin
            $display("PASS: all %0d beats matched", rd_idx);
        end else begin
            $display("FAIL: %0d errors", err_cnt);
        end

        $finish;
    end

endmodule
