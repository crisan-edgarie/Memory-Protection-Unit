module mux_16_1 #(
    parameter no_bits = 32
) (
    input wire[no_bits-1:0]i1,
    input wire[no_bits-1:0]i2,
    input wire[no_bits-1:0]i3,
    input wire[no_bits-1:0]i4,
    input wire[no_bits-1:0]i5,
    input wire[no_bits-1:0]i6,
    input wire[no_bits-1:0]i7,
    input wire[no_bits-1:0]i8,
    input wire[no_bits-1:0]i9,
    input wire[no_bits-1:0]i10,
    input wire[no_bits-1:0]i11,
    input wire[no_bits-1:0]i12,
    input wire[no_bits-1:0]i13,
    input wire[no_bits-1:0]i14,
    input wire[no_bits-1:0]i15,
    input wire[no_bits-1:0]i16,
    input wire[3:0]select,
    output wire[no_bits-1:0]data_o
);

    wire [no_bits-1:0]mux_1, mux_2, mux_3, mux_4;

    mux_4_1 #(.no_bits(no_bits)) m1(.i1(i1),.i2(i5),.i3(i9), .i4(i13),.select(select[3:2]),.data_o(mux_1));
    mux_4_1 #(.no_bits(no_bits)) m2(.i1(i2),.i2(i6),.i3(i10),.i4(i14),.select(select[3:2]),.data_o(mux_2));
    mux_4_1 #(.no_bits(no_bits)) m3(.i1(i3),.i2(i7),.i3(i11),.i4(i15),.select(select[3:2]),.data_o(mux_3));
    mux_4_1 #(.no_bits(no_bits)) m4(.i1(i4),.i2(i8),.i3(i12),.i4(i16),.select(select[3:2]),.data_o(mux_4));

    mux_4_1 #(.no_bits(no_bits)) m5(.i1(mux_1),.i2(mux_2),.i3(mux_3),.i4(mux_4),.select(select[1:0]),.data_o(data_o));

endmodule