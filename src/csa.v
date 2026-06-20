module csa #(
    parameter no_bits = 32
) (
    input wire[no_bits-1:0]op1,
    input wire[no_bits-1:0]op2,
    input wire cin,
    output wire[no_bits-1:0]sum 
);

    // TO-DO: make it a real csa with the cla carry logic

    wire [no_bits-1:0]carries;

    cla_carry_propagate_32 cp(
        .in1(op1),
        .in2(op2),
        .cin(cin),
        .cout(carries)
    );

    hac s0(
        .b1(op1[0]),
        .b2(op2[0]),
        .cin(cin),
        .sum(sum[0])
    );

    genvar i;
    generate
        for(i = 1; i < (no_bits); i = i + 1) begin : sum_generator
            hac sn(
                .b1(op1[i]),
                .b2(op2[i]),
                .cin(carries[i-1]),
                .sum(sum[i])
            );
        end
    endgenerate

endmodule