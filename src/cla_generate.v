module cla_generate(
    input wire op1, op2,
    output wire g
);

 assign g = op1 & op2;

endmodule