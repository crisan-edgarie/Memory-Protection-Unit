module cla_carry_propagate_32(
    input wire[31:0]in1,
    input wire[31:0]in2,
    input wire cin,
    output wire[31:0]cout
);

    cla_carry_propagate_4 #(.no_bits(4)) dut1 (.in1(in1[3:0]),.in2(in2[3:0]),.cin(cin),.cout(cout[3:0]));
    cla_carry_propagate_4 #(.no_bits(4)) dut2 (.in1(in1[7:4]),.in2(in2[7:4]),.cin(cout[3]),.cout(cout[7:4]));
    cla_carry_propagate_4 #(.no_bits(4)) dut3 (.in1(in1[11:8]),.in2(in2[11:8]),.cin(cout[7]),.cout(cout[11:8]));
    cla_carry_propagate_4 #(.no_bits(4)) dut4 (.in1(in1[15:12]),.in2(in2[15:12]),.cin(cout[11]),.cout(cout[15:12]));
    cla_carry_propagate_4 #(.no_bits(4)) dut5 (.in1(in1[19:16]),.in2(in2[19:16]),.cin(cout[15]),.cout(cout[19:16]));
    cla_carry_propagate_4 #(.no_bits(4)) dut6 (.in1(in1[23:20]),.in2(in2[23:20]),.cin(cout[19]),.cout(cout[23:20]));
    cla_carry_propagate_4 #(.no_bits(4)) dut7 (.in1(in1[27:24]),.in2(in2[27:24]),.cin(cout[23]),.cout(cout[27:24]));
    cla_carry_propagate_4 #(.no_bits(4)) dut8 (.in1(in1[31:28]),.in2(in2[31:28]),.cin(cout[27]),.cout(cout[31:28]));

endmodule