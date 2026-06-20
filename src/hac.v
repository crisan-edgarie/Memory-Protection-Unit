module hac(
    input wire b1,
    input wire b2,
    input wire cin,
    output wire sum
);

    assign sum = b1 ^ b2 ^ cin;

endmodule