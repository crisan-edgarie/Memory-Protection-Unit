module tri_state_buffer #(
    parameter no_bits = 32
)(
    input wire [no_bits-1:0]data_i,
    input wire enable,
    output wire [no_bits-1:0]data_o
);
    assign data_o = (enable) ? data_i : {no_bits{1'bz}}; 

endmodule