module mux_4_1 #(
    parameter no_bits = 32
) (
    input wire[no_bits-1:0]i1,
    input wire[no_bits-1:0]i2,
    input wire[no_bits-1:0]i3,
    input wire[no_bits-1:0]i4,
    input wire[1:0]select,
    output wire[no_bits-1:0]data_o
);

    wire [no_bits-1:0]mux_1, mux_2;

    mux_2_1 #(.no_bits(no_bits)) m1(.i1(i1),.i2(i3),.select(select[1]),.data_o(mux_1));
    mux_2_1 #(.no_bits(no_bits)) m2(.i1(i2),.i2(i4),.select(select[1]),.data_o(mux_2));

    mux_2_1 #(.no_bits(no_bits)) m3(.i1(mux_1),.i2(mux_2),.select(select[0]),.data_o(data_o));

endmodule