module address_check #(
    parameter no_bits = 32,
    parameter prog_ranges = 2
) (
    input wire clk, rst,
    input wire[no_bits-1:0]addr_i,
    input wire[3:0]master_id,
    input wire[prog_ranges-1:0][no_bits-1:0]ranges_mppa,
    input wire[prog_ranges-1:0][no_bits-1:0]ranges_saddr,
    input wire[prog_ranges-1:0][no_bits-1:0]ranges_eaddr,
    input wire enable_compute,
    input wire enable_result,
    input wire [15:0]aids_mask,
    output wire[prog_ranges-1:0]in_range,
    output wire nra, // non range address ie an address that is not in any range
    output wire rfidr // range found id rejected
);

    wire [15:0]r1_aids;
    wire [15:0]r2_aids;

    wire r1_aidx;
    wire r2_aidx;

    assign r1_aids = ranges_mppa[0][25:10] & aids_mask;
    assign r2_aids = ranges_mppa[1][25:10] & aids_mask;

    assign r1_aidx = ranges_mppa[0][9];
    assign r2_aidx = ranges_mppa[1][9];

    wire r1_master_en;
    wire r2_master_en;

    wire r1_enable_o; 
    assign r1_enable_o = ranges_mppa[0][8];
    wire r2_enable_o;
    assign r2_enable_o = ranges_mppa[1][8];

    //should add a generate to instantiate range_check for each range
    range_check #(.no_bits(32))
    r1(
        .clk(clk),
        .rst(rst),
        .addr_i(addr_i),
        .range_saddr(ranges_saddr[0]),
        .range_eaddr(ranges_eaddr[0]),
        .enable_compute(enable_compute),
        .enable_result(enable_result),
        .in_range(in_range[0])
    );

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
        .select(master_id),
        .data_o(r1_master_en)
    );

    range_check #(.no_bits(32))
    r2(
        .clk(clk),
        .rst(rst),
        .addr_i(addr_i),
        .range_saddr(ranges_saddr[1]),
        .range_eaddr(ranges_eaddr[1]),
        .enable_compute(enable_compute),
        .enable_result(enable_result),
        .in_range(in_range[1])
    );

    mux_16_1 #(.no_bits(1)) 
    mux_r2(
        .i1(r2_aids[0]),
        .i2(r2_aids[1]),
        .i3(r2_aids[2]),
        .i4(r2_aids[3]),
        .i5(r2_aids[4]),
        .i6(r2_aids[5]),
        .i7(r2_aids[6]),
        .i8(r2_aids[7]),
        .i9(r2_aids[8]),
        .i10(r2_aids[9]),
        .i11(r2_aids[10]),
        .i12(r2_aids[11]),
        .i13(r2_aids[12]),
        .i14(r2_aids[13]),
        .i15(r2_aids[14]),
        .i16(r2_aids[15]),
        .select(master_id),
        .data_o(r2_master_en)
    );

    assign nra = ~(
        (in_range[0] & (r1_master_en | (~r1_master_en & r1_aidx))) | 
        (in_range[1] & (r2_master_en | (~r2_master_en & r2_aidx)))
    );

    assign rfidr = (
        (in_range[0] & (~r1_master_en & ~r1_aidx) & r1_enable_o) | 
        (in_range[1] & (~r2_master_en & ~r2_aidx) & r2_enable_o)
    );


endmodule