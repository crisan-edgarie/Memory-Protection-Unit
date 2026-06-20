module testbench();

    reg clk = 1'b0;
    reg [31:0]mppa = 32'h00000c74 ;
    reg [3:0]m_id = 4'b0;

    wire [15:0]r1_aids;
    wire r1_master_en;

    assign r1_aids = mppa[25:10];

    always #5 clk = ~clk;
    
    initial begin
        #10 m_id = 4'd2;
        #10 m_id = 4'd3;
        #10 m_id = 4'd10;
        #10 m_id = 4'd1;
        #10 m_id = 4'd0;
        #20 $finish;
    end

    mux_16_1 #(.no_bits(1)) 
    mux_r1(
        .i1(r1_aids[0]),
        .i2(r1_aids[1]),
        .i3(r1_aids[2]),
        .i4(r1_aids[3]),
        .i5(r1_aids[4]),
        .i6(r1_aids[5]),
        .i7(r1_aids[6]),
        .i8(r1_aids[7]),
        .i9(r1_aids[8]),
        .i10(r1_aids[9]),
        .i11(r1_aids[10]),
        .i12(r1_aids[11]),
        .i13(r1_aids[12]),
        .i14(r1_aids[13]),
        .i15(r1_aids[14]),
        .i16(r1_aids[15]),
        .select(m_id),
        .data_o(r1_master_en)
    );

     initial begin
        // ADDED 'strb' to the monitor string
        $monitor("Master en on aids:%b with m_id:%d: %b", r1_aids, m_id, r1_master_en);
    end

endmodule