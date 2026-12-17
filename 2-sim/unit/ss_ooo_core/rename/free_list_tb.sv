module free_list_tb();


    free_list dut (
        .clk(),
        .rst_n(),
        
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

endmodule