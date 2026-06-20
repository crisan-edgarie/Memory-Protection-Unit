module cla_propagate(
    input wire op1, op2,
    output wire p
);

    assign p = op1 | op2;

endmodule