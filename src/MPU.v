module MPU(
    input wire clk, rst,
    input wire strb,
    input wire [3:0]master_id,
    input wire [2:0]rwx, //read, write or fetch
    input wire [31:0]addr_i,

    input wire cfg, // HIGH when configuring inside regs
    input wire rwcfg, //read, write for config, 0 read, 1 write
    input wire [31:0]config_addr,
    input wire [31:0]config_data,

    input wire prm, // privilege mode
    input wire [1:0]scrt_lvl, // security level

    // TO DO change to wire and make it 0 even when fault so that the instr can finish and fire the interrupt
    output tri [31:0] addr_o, // if fault then high impedance on the bus to the memory
    output wire valid_o,

    output wire mpu_addr_err_int,
    output wire mpu_prot_err_int,

    output tri  [31:0] data_o, // config data bus, may hold reg data or addresses

    output wire [31:0] flt_addr_o,
    output wire [31:0] flt_sts_o
);

    wire [31:0]safe_addr_in;
    wire [31:0]safe_conf_addr_in;
    wire [31:0]safe_config_data_in;

    wire [1:0]old_state;
    wire [1:0]state;
    wire enable_compute;
    wire enable_result;
    wire cycle_o;
    wire enable_o;

    wire [31:0]ienset; //interrupt enable 
    wire [31:0]irawstat;
    wire [31:0]iraw_data_i;
    wire iraw_en;
    wire pending_flt;
   
    // addr.width(alignment)_num.fixed_num.prog_num.aids_reserved_assume.allowed
    localparam [7:0]addr_width = 8'b00000000;
    localparam [3:0]num_fixed  = 4'b0010;
    localparam [3:0]num_prog   = 4'b0010;
    localparam [3:0]num_aids   = 4'b1010;
    localparam [10:0]reserved  = 11'b00000000000;
    localparam assume_allowed  = 1'b1;

    localparam [31:0]mppa_mask = ~(32'hFC000100);

    wire [31:0]saved_addr_in;
    wire [2:0]saved_rwx;
    wire [3:0]saved_master_id;
    wire [1:0]saved_scrt_lvl;
    wire saved_prm;

    reg [31:0]config_reg = {addr_width, num_fixed, num_prog, num_aids, reserved, assume_allowed};// configuration register

    wire [15:0]aids_mask;

    wire [31:0]range1_mppa; 
    wire [31:0]range1_saddr;
    wire [31:0]range1_eaddr;

    wire [31:0]range2_mppa;
    wire [31:0]range2_saddr;
    wire [31:0]range2_eaddr;

    wire [1:0][31:0]ranges_mppa;
    wire [1:0][31:0]ranges_saddr;
    wire [1:0][31:0]ranges_eaddr;

    wire [1:0]ranges_prot_flt;
    wire [7:0]r1_prot_status;
    wire [7:0]r2_prot_status;
    wire r1_prot_flt;
    wire r2_prot_flt;

    // used as enabler for protection_check when addr is in a range
    wire [1:0]in_range; // bit i that represents if the addr_in is in range i
    wire nra; // non range address ie an address that is not in any range
    wire rfidr;
    wire range_aid_flt;
    wire range_addr_flt;

    wire [31:0]fault_addr; // addr of the protection fault
    wire [31:0]fault_status; // satus for the fault, details

    wire [63:0]mpu_reg_en;
    wire prot_flt; // protection_fault;
    wire addr_flt; // address fault
    wire flt; // fault incoming
    // reserved[31:24]_MID[23:16]_PRIVID[15:12]_ROP_NS[10]_TYPE[9:0]; MID=PRIVID for now; ROP - range or protection (fault)
    wire [31:0]fltstat; // error code that explains the fault;

    // ====================================================
    // -------------FSM Logic------------------------------
    // ====================================================
    fsm states(
        .clk(clk),
        .rst(rst),
        .cfg(cfg),
        .strb(strb),
        .state(state),
        .old_state(old_state)
    );

    assign enable_compute = state[0] & ~state[1];
    assign enable_result = ~state[0] &  state[1];

    assign cycle_o = (old_state[0] & ~old_state[1]) & (~state[0] & state[1]);
    assign enable_o = cycle_o & clk; // state change from load to res


    // ====================================================
    // --------Synchronous Input Saving--------------------
    // ====================================================
    en_register #(.no_bits(4)) mid(
        .clk(clk),
        .rst(rst),
        .data_i(master_id),
        .enable(strb),
        .rd(1'b0),
        .wr(strb),
        .dalways_o(saved_master_id),
        .data_o()
    ); 

    en_register #(.no_bits(3)) acccess_type(
        .clk(clk),
        .rst(rst),
        .data_i(rwx),
        .enable(strb),
        .rd(1'b0),
        .wr(strb),
        .dalways_o(saved_rwx),
        .data_o()
    ); 

    en_register #(.no_bits(2)) scrtl(
        .clk(clk),
        .rst(rst),
        .data_i(scrt_lvl),
        .enable(strb),
        .rd(1'b0),
        .wr(strb),
        .dalways_o(saved_scrt_lvl),
        .data_o()
    ); 

    en_register #(.no_bits(1)) priv(
        .clk(clk),
        .rst(rst),
        .data_i(prm),
        .enable(strb),
        .rd(1'b0),
        .wr(strb),
        .dalways_o(saved_prm),
        .data_o()
    ); 

    // ====================================================
    // --------Address/Data Normalisation & Decode Logic---
    // ====================================================
    en_register addr(
        .clk(clk),
        .rst(rst),
        .data_i(safe_addr_in),
        .enable(strb),
        .rd(1'b0),
        .wr(strb),
        .dalways_o(saved_addr_in),
        .data_o()
    ); 

    mux_2_1 #(.no_bits(32))
    normalize_addr_i(
        .i1(addr_i),
        .i2(32'b0),
        .select(cfg),
        .data_o(safe_addr_in)
    ); // make addr sumable from Z cuz z and 0 => 0

    mux_2_1 #(.no_bits(32))
    normalize_conf_addr_i(
        .i1(32'b0),
        .i2(config_addr),
        .select(cfg),
        .data_o(safe_conf_addr_in)
    ); // make addr sumable from Z cuz z and 0 => 0

    mux_2_1 #(.no_bits(32))
    normalize_conf_data_i(
        .i1(32'b0),
        .i2(config_data),
        .select(cfg & rwcfg),
        .data_o(safe_config_data_in)
    ); // make data usable from Z cuz z and 0 => 0

    addr_decoder_4b_align_64 dec(
        .addr_i(safe_conf_addr_in),
        .enables_o(mpu_reg_en)
    ); // decode the address to enable an internal mpu register

    // ====================================================
    // -------------MPU Config Registers(RO)---------------
    // ====================================================

    tri_state_buffer #(.no_bits(32)) conf(
        .data_i(config_reg),
        .enable(mpu_reg_en[1]),
        .data_o(data_o)
    );

    assign aids_mask = { {(16-num_aids){1'b0}} , {num_aids{1'b1}} };

    // ====================================================
    // -------------Interrupt Registers--------------------
    // ====================================================
    en_register ien(
        .clk(clk),
        .rst(rst),
        .data_i(config_data & {{30{1'b0}}, 2'b11}),
        .enable(mpu_reg_en[2]),
        .rd(~rwcfg),
        .wr(rwcfg),
        .dalways_o(ienset),
        .data_o(data_o)
    );  // when lsb[0:1] is set to 1, enable that int, also when cleared to 0 they are disabled

    assign iraw_data_i =( 
                            ( {32{mpu_reg_en[3] & rwcfg}} & safe_config_data_in & ienset) | // write to force int
                            ( {{30{1'b0}}, addr_flt, prot_flt}) | // fault
                            (~({32{mpu_reg_en[63] & rwcfg}} & safe_config_data_in) & irawstat ) // write to clear int
                            // last value as to append the int bit being set/cleared
                        );

    assign iraw_en = ((mpu_reg_en[3] | mpu_reg_en[63]) & rwcfg) | flt;

    en_register iraw(
        .clk(clk),
        .rst(rst),
        .data_i(iraw_data_i),
        .enable(iraw_en),
        .rd(1'b0),
        .wr(1'b1),
        .dalways_o(irawstat),
        .data_o(data_o)
    );// read pending interrupts

    assign mpu_addr_err_int = irawstat[1];
    assign mpu_prot_err_int = irawstat[0];

    assign pending_flt = irawstat[1] | irawstat[0];

    // ====================================================
    // -------------Range Registers & Range-In Logic-------
    // ====================================================

    // ====================================================
    // -------------Range 1--------------------------------
    // ====================================================
    en_register r1mppa(
        .clk(clk),
        .rst(rst),
        .data_i((config_data & mppa_mask) | {{23{1'b0}},1'b1,{8{1'b0}}}),
        .enable(mpu_reg_en[6]),
        .rd(~rwcfg),
        .wr(rwcfg),
        .dalways_o(range1_mppa),
        .data_o(data_o)
    );

    en_register r1saddr(
        .clk(clk),
        .rst(rst),
        .data_i(config_data),
        .enable(mpu_reg_en[7]),
        .rd(~rwcfg),
        .wr(rwcfg),
        .dalways_o(range1_saddr),
        .data_o(data_o)
    );

    en_register r1eaddr(
        .clk(clk),
        .rst(rst),
        .data_i(config_data),
        .enable(mpu_reg_en[8]),
        .rd(~rwcfg),
        .wr(rwcfg),
        .dalways_o(range1_eaddr),
        .data_o(data_o)
    );

    // ====================================================
    // -------------Range 2--------------------------------
    // ====================================================
    en_register r2mppa(
        .clk(clk),
        .rst(rst),
        .data_i((config_data & mppa_mask) | {{23{1'b0}},1'b1,{8{1'b0}}}),
        .enable(mpu_reg_en[9]),
        .rd(~rwcfg),
        .wr(rwcfg),
        .dalways_o(range2_mppa),
        .data_o(data_o)
    );

    en_register r2saddr(
        .clk(clk),
        .rst(rst),
        .data_i(config_data),
        .enable(mpu_reg_en[10]),
        .rd(~rwcfg),
        .wr(rwcfg),
        .dalways_o(range2_saddr),
        .data_o(data_o)
    );

    en_register r2eaddr(
        .clk(clk),
        .rst(rst),
        .data_i(config_data),
        .enable(mpu_reg_en[11]),
        .rd(~rwcfg),
        .wr(rwcfg),
        .dalways_o(range2_eaddr),
        .data_o(data_o)
    );
    // leave space for 14 more ranges

    // ====================================================
    // -------------Range-In Logic-------------------------
    // ====================================================  

    assign ranges_mppa[0] = range1_mppa;
    assign ranges_mppa[1] = range2_mppa;

    assign ranges_saddr[0] = range1_saddr;
    assign ranges_saddr[1] = range2_saddr;

    assign ranges_eaddr[0] = range1_eaddr;
    assign ranges_eaddr[1] = range2_eaddr;

    address_check #(.no_bits(32),.prog_ranges(2)) 
    ac(
        .clk(clk),
        .rst(rst),
        .master_id(saved_master_id),
        .addr_i(safe_addr_in),
        .ranges_mppa(ranges_mppa),
        .ranges_saddr(ranges_saddr),
        .ranges_eaddr(ranges_eaddr),
        .enable_compute(strb), 
        .enable_result(enable_result),
        .aids_mask(aids_mask),
        .in_range(in_range),
        .nra(nra),
        .rfidr(rfidr)
    );

    // ====================================================
    // -------------Fault Registers------------------------
    // ====================================================
    en_register fltaddr(
        .clk(clk),
        .rst(rst),
        .data_i(saved_addr_in),
        .enable(mpu_reg_en[4] | flt),
        .rd(~rwcfg & mpu_reg_en[4]),
        .wr(flt), // prot-flt
        .dalways_o(fault_addr),
        .data_o(data_o)
    ); // we only read the addr

    tri_state_buffer #(.no_bits(32)) flt_addr_en_out(
        .data_i(fault_addr),
        .enable(pending_flt),
        .data_o(flt_addr_o)
    );

    assign fltstat = {{7{1'b0}},{1'b0,1'b0,1'b0,1'b0,master_id},master_id,~prot_flt,scrt_lvl,{range_addr_flt,range_aid_flt,{r1_prot_status | r2_prot_status}}};

    en_register fltsts(
        .clk(clk),
        .rst(rst),
        .data_i(fltstat),
        .enable(mpu_reg_en[5] | flt),
        .rd(~rwcfg & mpu_reg_en[5]),
        .wr(flt),
        .dalways_o(fault_status),
        .data_o(data_o)
    ); // we only read the status

    tri_state_buffer #(.no_bits(32)) flt_status_en_out(
        .data_i(fault_status),
        .enable(pending_flt),
        .data_o(flt_sts_o)
    );

    // ====================================================
    // -------------Ranges Protection Check Logic----------
    // ====================================================  
    protection_check p1(
        .mppa_data(range1_mppa),
        .rwx(saved_rwx),
        .prm(saved_prm),
        .scrt_lvl(saved_scrt_lvl),
        .enable(in_range[0]),
        .flt(ranges_prot_flt[0]),
        .flt_status(r1_prot_status)
    );

    mux_2_1 #(.no_bits(1)) m_r1_prot_flt(
        .i1(1'b0),
        .i2(ranges_prot_flt[0]),
        .select(cycle_o),
        .data_o(r1_prot_flt)
    );

    protection_check p2(
        .mppa_data(range2_mppa),
        .rwx(saved_rwx),
        .prm(saved_prm),
        .scrt_lvl(saved_scrt_lvl),
        .enable(in_range[1]),
        .flt(ranges_prot_flt[1]),
        .flt_status(r2_prot_status)
    );

    mux_2_1 #(.no_bits(1)) m_r2_prot_flt(
        .i1(1'b0),
        .i2(ranges_prot_flt[1]),
        .select(cycle_o),
        .data_o(r2_prot_flt)
    );

    assign prot_flt = r1_prot_flt | r2_prot_flt;

    assign range_aid_flt = (nra & rfidr);

    assign range_addr_flt = (nra & ~assume_allowed);

    assign addr_flt = range_aid_flt | range_addr_flt;

    assign flt      = (prot_flt | addr_flt);

    assign valid_o  = ~flt & enable_o;

    tri_state_buffer #(.no_bits(32)) addr_o_bus(
        .data_i(saved_addr_in),
        .enable(valid_o),
        .data_o(addr_o)
    );

endmodule