module addr_decoder_4b_align_64(
    input wire[31:0]addr_i,
    output wire[63:0]enables_o
);

    wire [31:0]normalized_addr;

    assign normalized_addr = addr_i >> 2; // addr_i / 4

    assign enables_o = (64'b1 << normalized_addr[5:0]);

endmodule