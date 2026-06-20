module range_check #(
    parameter no_bits = 32
) (
    input wire clk, rst,
    input wire[no_bits-1:0]addr_i,
    input wire[no_bits-1:0]range_saddr,
    input wire[no_bits-1:0]range_eaddr,
    input wire enable_result,
    input wire enable_compute,
    output wire in_range
);

    wire [no_bits-1:0]temp_sum_lower, temp_sum_greater;

    en_csa #(.no_bits(no_bits)) 
    lower(
        .clk(clk),
        .rst(rst),
        .op1(addr_i),
        .op2(~range_saddr),
        .cin(1'b1),
        .enable(enable_compute),
        .sum(temp_sum_lower)
    );

    en_csa #(.no_bits(no_bits)) 
    greater(
        .clk(clk),
        .rst(rst),
        .op1(range_eaddr),
        .op2(~addr_i),
        .cin(1'b1),
        .enable(enable_compute),
        .sum(temp_sum_greater)
    ); 

    assign in_range = enable_result & (~temp_sum_lower[no_bits-1] & ~temp_sum_greater[no_bits-1]);

endmodule