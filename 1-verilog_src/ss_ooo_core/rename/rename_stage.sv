module rename_stage (
    input  logic clk,
    input  logic rst_n

);

    srat spec_rat (
        .clk(clk),
        .rst_n(rst_n),

        .rs1_a(),
        .rs2_a(),
        .rd_a(),
        .rs1_b(),
        .rs2_b(),
        .rd_b(),

        .preg1_a(),
        .preg2_a(),
        .preg1_b(),
        .preg2_b(),

        .old_rd_preg_a(),
        .old_rd_preg_b(),

        .we(),
        .new_rd_preg_a(),
        .new_rd_preg_b(),

        .ckpt_save(),
        .ckpt_save_id(),
        .ckpt_restore(),
        .ckpt_restore_id()
    );

    free_list free_list (
        .clk(clk),
        .rst_n(rst_n),
        
        .alloc_req(),
        .alloc_ready(),
        
        .alloc_preg0(),
        .alloc_preg1(),

        .rob_free_valid(),
        .rob_preg0(),
        .rob_preg1(),

        .rec_free_valid(),
        .rec_preg0(),
        .rec_preg1()
    );

    recovery_buffer recovery_buffer (
        .clk(clk),
        .rst_n(rst_n),

        .push_valid(),
        .push_preg0(),
        .push_preg1(),
        .full(),

        .rec_free_valid(),
        .rec_preg0(),
        .rec_preg1()
    );

endmodule