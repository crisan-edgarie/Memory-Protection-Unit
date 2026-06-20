module testbench();

    localparam no_bits = 32;

    // --- Inputs to MPU ---
    reg clk = 1'b0;
    reg rst = 1'b0;
    reg strb = 1'b0; // ADDED: Strobe signal
    reg [3:0] master_id = 4'b0;
    reg [2:0] rwx = 3'b000;
    reg [1:0] scrt_lvl = 2'b10; // 00=NS, 01=Debug, 10=Secure
    reg [no_bits-1:0] addr_i = {no_bits{1'bz}};
    
    reg cfg = 1'b0;
    reg rwcfg = 1'b0;
    reg [no_bits-1:0] config_addr = {no_bits{1'bz}};
    reg [no_bits-1:0] config_data = {no_bits{1'bz}};
    reg prm = 1'b0;

    // --- Outputs from MPU ---
    wire [no_bits-1:0] addr_o;
    wire valid_o; 
    wire mpu_addr_err_int;
    wire mpu_prot_err_int;
    wire mpu_int_addr_out;
    tri  [no_bits-1:0] data_o;
    wire [no_bits-1:0] flt_addr_o;
    wire [no_bits-1:0] flt_sts_o;

    // CLK TICK (10ns period)
    always #5 clk = ~clk;

    // ==========================================
    // Instantiate the Device Under Test (DUT)
    // ==========================================
    MPU dut (
        .clk(clk), .rst(rst), .strb(strb), // Hooked up STRB
        .master_id(master_id), .rwx(rwx), .addr_i(addr_i),
        .cfg(cfg), .rwcfg(rwcfg), .config_addr(config_addr), .config_data(config_data),
        .prm(prm), .scrt_lvl(scrt_lvl),
        .addr_o(addr_o), .valid_o(valid_o), 
        .mpu_addr_err_int(mpu_addr_err_int), .mpu_prot_err_int(mpu_prot_err_int), .data_o(data_o), 
        .flt_addr_o(flt_addr_o), .flt_sts_o(flt_sts_o)
    );

    // ==========================================
    // Setup Waveform Dumping
    // ==========================================
    initial begin
        $dumpfile("dump.vcd");
        $dumpvars(0, testbench);
    end

    // ==========================================
    // Main Test Sequence 
    // ==========================================
    initial begin
        // 1. Assert Asynchronous Reset
        #0;
        $display("\n=======================================");
        $display("          INITIALIZING RESET           ");
        $display("=======================================");
        rst <= 1'b0;
        strb <= 1'b0; // Ensure strb starts LOW
        cfg <= 1'b0; 
        rwcfg <= 1'b0;
        prm <= 1'b0;
        rwx <= 3'b000;
        master_id <= 4'b0;
        scrt_lvl <= 2'b10;
        addr_i <= {no_bits{1'bz}};
        config_addr <= {no_bits{1'bz}};
        config_data <= {no_bits{1'bz}};
        
        // 2. Release Reset 
        #20;
        rst <= 1'b1;

        // 3. Configure MPU Ranges (WRITE)
        #10;
        $display("\n=======================================");
        $display("       CONFIGURING MPU REGISTERS       ");
        $display("=======================================");
        cfg <= 1'b1;
        rwcfg <= 1'b1;

        $display("-> Writing Range 1 (0x10 to 0x40) | MPPA: Secure, Debug, Supv RW, User R");
        #10; config_addr <= 32'h18; config_data <= 32'h00000C74; 
        #10; config_addr <= 32'h1C; config_data <= 32'h0000_0010; 
        #10; config_addr <= 32'h20; config_data <= 32'h0000_0040; 
        
        $display("-> Writing Range 2 (0x100 to 0x200) | MPPA: Non-Sec Allowed, No Debug, Supv RWX, User None");
        #10; config_addr <= 32'h24; config_data <= 32'h000018B8; 
        #10; config_addr <= 32'h28; config_data <= 32'h0000_0100; 
        #10; config_addr <= 32'h2C; config_data <= 32'h0000_0200; 

        // 4. Verify Configuration (READ)
        #10;
        $display("\n=======================================");
        $display("       VERIFYING MPU REGISTERS         ");
        $display("=======================================");
        cfg <= 1'b1; 
        rwcfg <= 1'b0; // Lock Write, Enable Read
        
        $display("-> Reading R1 MPPA");
        config_addr <= 32'h18; 
        #10;
        $display("-> Reading R1 Start Address");
        config_addr <= 32'h1C; 
        #10; 
        $display("-> Reading R2 Start Address");
        config_addr <= 32'h28; 

        // 5. Enter Execution Mode
        #10;
        $display("\n=======================================");
        $display("         ENTERING EXECUTION MODE       ");
        $display("=======================================");
        cfg <= 1'b0; 
        rwcfg <= 1'b0; 
        config_addr <= {no_bits{1'bz}};
        config_data <= {no_bits{1'bz}};
        #20; 

        // ==========================================
        // Thorough Access Tests
        // Note: strb is driven HIGH with addr_i, then drops to LOW.
        // ==========================================

        $display("\n[TEST] Basic Valid Secure Supervisor Read (Range 1)");
        strb <= 1'b1; addr_i <= 32'h0000_0020; master_id <= 4'd1; scrt_lvl <= 2'b01; rwx <= 3'b100; prm <= 1'b1; 
        #10; strb <= 1'b0;  addr_i <= {no_bits{1'bz}}; #10; // Drop strb to reset pipeline

        $display("\n[TEST] AIDs Fault: Master 3 Not Allowed (Range 1)");
        strb <= 1'b1; addr_i <= 32'h0000_0020; master_id <= 4'd3; scrt_lvl <= 2'b10; rwx <= 3'b100; prm <= 1'b1; 
        #10; strb <= 1'b0;  addr_i <= {no_bits{1'bz}}; #10;

        $display("\n[TEST] Security Fault: Non-Secure Read on Secure Zone (Range 1)");
        strb <= 1'b1; addr_i <= 32'h0000_0020; master_id <= 4'd1; scrt_lvl <= 2'b00; rwx <= 3'b100; prm <= 1'b1; 
        #10; strb <= 1'b0;  addr_i <= {no_bits{1'bz}}; #10;

        $display("\n[TEST] Valid Non-Secure Read (Range 2 allows NS)");
        strb <= 1'b1; addr_i <= 32'h0000_0150; master_id <= 4'd1; scrt_lvl <= 2'b00; rwx <= 3'b100; prm <= 1'b1; 
        #10; strb <= 1'b0; addr_i <= {no_bits{1'bz}}; #10;

        $display("\n[TEST] Debug access on debug zone (Range 1)");
        strb <= 1'b1; addr_i <= 32'h0000_0020; master_id <= 4'd1; scrt_lvl <= 2'b01; rwx <= 3'b100; prm <= 1'b1; 
        #10; strb <= 1'b0;  addr_i <= {no_bits{1'bz}}; #10;

        $display("\n[TEST] Invalid Emulator/Debug Read (Range 2 does not allow Emu)");
        strb <= 1'b1; addr_i <= 32'h0000_0150; master_id <= 4'd1; scrt_lvl <= 2'b01; rwx <= 3'b100; prm <= 1'b1; 
        #10; strb <= 1'b0;  addr_i <= {no_bits{1'bz}}; #10;

        $display("\n[TEST] Privilege Fault: User Write on Read-Only Zone (Range 1)");
        strb <= 1'b1; addr_i <= 32'h0000_0020; master_id <= 4'd1; scrt_lvl <= 2'b10; rwx <= 3'b010; prm <= 1'b0; 
        #10; strb <= 1'b0;  addr_i <= {no_bits{1'bz}}; #10;

        $display("\n[TEST] Privilege Fault: User Read on No-Access Zone (Range 2)");
        strb <= 1'b1; addr_i <= 32'h0000_0150; master_id <= 4'd1; scrt_lvl <= 2'b10; rwx <= 3'b100; prm <= 1'b0; 
        #10; strb <= 1'b0;  addr_i <= {no_bits{1'bz}}; #10;

        $display("\n[TEST] Non-Range Address Check (Out of Bounds)");
        strb <= 1'b1; addr_i <= 32'h0000_00A0; master_id <= 4'd1; scrt_lvl <= 2'b10; rwx <= 3'b100; prm <= 1'b1; 
        #10; strb <= 1'b0;  addr_i <= {no_bits{1'bz}}; #10;

        $display("\n=======================================");
        $display("          SIMULATION COMPLETE          ");
        $display("=======================================\n");
        #20 $finish;
    end

    // ==========================================
    // Monitoring
    // ==========================================
    initial begin
        // ADDED 'strb' to the monitor string
        $monitor("Time %4t: rst=%b strb=%b cfg=%b rwcfg=%b prm=%b rwx=%b m_id=%h scrt=%b FSM=%b olf_FSM=%b | addr_i=%h cfg_adr=%h cfg_dat=%h | addr_o=%h | data_o=%h | VAL=%b ENABLE_O=%b IN_RNG=%b NRA=%b FLT=%b", 
                  $time, rst, strb, cfg, rwcfg, prm, rwx, master_id, scrt_lvl, dut.state,dut.old_state, addr_i, config_addr, config_data, addr_o, data_o, valid_o, dut.enable_o, dut.in_range, dut.nra, dut.prot_flt);
    end

endmodule