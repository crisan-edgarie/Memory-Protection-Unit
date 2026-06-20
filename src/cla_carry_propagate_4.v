module cla_carry_propagate_4 #(
    parameter no_bits = 4
)
    (
    input wire [no_bits-1:0] in1,
    input wire [no_bits-1:0] in2,
    input wire cin,
    output wire [no_bits-1:0] cout
);

    wire p0, p1, p2, p3, g0, g1, g2, g3;

    cla_propagate ip0(.op1(in1[0]),.op2(in2[0]), .p(p0)); // instance propragate for p0
    cla_propagate ip1(.op1(in1[1]),.op2(in2[1]), .p(p1));
    cla_propagate ip2(.op1(in1[2]),.op2(in2[2]), .p(p2));
    cla_propagate ip3(.op1(in1[3]),.op2(in2[3]), .p(p3));

    cla_generate ig0(.op1(in1[0]),.op2(in2[0]), .g(g0)); // instance propagate for g0
    cla_generate ig1(.op1(in1[1]),.op2(in2[1]), .g(g1));
    cla_generate ig2(.op1(in1[2]),.op2(in2[2]), .g(g2));
    cla_generate ig3(.op1(in1[3]),.op2(in2[3]), .g(g3));

    assign cout[0] = g0 | (p0 & cin);
    assign cout[1] = g1 | (g0 & p1) | (p0 & p1 & cin);
    assign cout[2] = g2 | (g1 & p2) | (g0 & p1 & p2) | (p0 & p1 & p2 & cin);
    assign cout[3] = g3 | (g2 & p3) | (g1 & p2 & p3) | (g0 & p1 & p2 & p3) | (p0 & p1 & p2 & p3 & cin);

endmodule