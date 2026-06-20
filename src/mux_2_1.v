module mux_2_1 #(
    parameter no_bits = 32
) (
    input wire[no_bits-1:0]i1,
    input wire[no_bits-1:0]i2,
    input wire select,
    output wire[no_bits-1:0]data_o
);

    assign data_o = (i1 & {no_bits{~select}}) | (i2 & {no_bits{select}});

endmodule
