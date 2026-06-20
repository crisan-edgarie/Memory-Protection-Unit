module testbench();

    localparam no_bits = 32;

    // --- Inputs to MPU ---
    reg clk = 1'b0;
    reg rst = 1'b0;
    reg [3:0] master_id = 4'b0;
    reg [2:0] rwx = 3'b000;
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
    // Positive edges happen at 5, 15, 25, 35...
    // Negative edges happen at 10, 20, 30, 40...
    always #5 clk = ~clk;

    // ==========================================
    // Instantiate the Device Under Test (DUT)
    // ==========================================
    MPU dut (
        .clk(clk), .rst(rst), .master_id(master_id), .rwx(rwx), .addr_i(addr_i),
        .cfg(cfg), .rwcfg(rwcfg), .config_addr(config_addr), .config_data(config_data),
        .prm(prm), .addr_o(addr_o), .valid_o(valid_o), 
        .mpu_addr_err_int(mpu_addr_err_int), .mpu_prot_err_int(mpu_prot_err_int), 
        .mpu_int_addr_out(mpu_int_addr_out), .data_o(data_o), 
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
    // Main Test Sequence (Tick-Based, Non-Blocking)
    // ==========================================
    initial begin
        // 1. Assert Asynchronous Reset
        #0; 
        rst <= 1'b0;
        cfg <= 1'b0; 
        rwcfg <= 1'b0;
        prm <= 1'b0;
        rwx <= 3'b000;
        master_id <= 4'b0;
        addr_i <= {no_bits{1'bz}};
        config_addr <= {no_bits{1'bz}};
        config_data <= {no_bits{1'bz}};
        
        // 2. Release Reset (Wait 20 ticks / 2 full clock cycles)
        #20; 
        rst <= 1'b1;

        // 3. Configure MPU Ranges (WRITE)
        #10; // Wait 1 cycle (Assignments happen on negedge)
        cfg <= 1'b1; 
        rwcfg <= 1'b1;

        // SETUP RANGE 1: 0x10 to 0x40
        #10;
        config_addr <= 32'h18; 
        config_data <= 32'b111_100;
        
        #10;
        config_addr <= 32'h1C; 
        config_data <= 32'h0000_0010; 
        
        #10;
        config_addr <= 32'h20; 
        config_data <= 32'h0000_0040; 

        // SETUP RANGE 2: 0x100 to 0x200
        #10;
        config_addr <= 32'h24; 
        config_data <= 32'b111_000;
        
        #10;
        config_addr <= 32'h28; 
        config_data <= 32'h0000_0100; 
        
        #10;
        config_addr <= 32'h2C; 
        config_data <= 32'h0000_0200; 

        // 4. Verify Configuration (READ)
        #10;
        cfg <= 1'b1; 
        rwcfg <= 1'b0; // Lock Write, Enable Read
        
        config_addr <= 32'h18; // Check R1 MPPA
        #10;
        config_addr <= 32'h1C; // Check R1 Start
        #10; 
        config_addr <= 32'h20; // Check R1 End
        #10; 
        config_addr <= 32'h28; // Check R2 Start

        // 5. Enter Execution Mode
        #10;
        cfg <= 1'b0; 
        rwcfg <= 1'b0; // Lock config bus
        config_addr <= {no_bits{1'bz}}; // Clear config lines for clarity
        config_data <= {no_bits{1'bz}};

        // Wait 20 ticks (2 cycles) for FSM to transition: RES -> LOAD -> RES
        #20; 

        // --- Testing Range 1 (0x10 - 0x40) ---
        // Valid Supv Read
        addr_i <= 32'h0000_0020; rwx <= 3'b100; prm <= 1'b1; 
        #20; // Wait 2 cycles for MPU evaluation 

        // Valid Supv Write
        addr_i <= 32'h0000_0020; rwx <= 3'b010; prm <= 1'b1; 
        #20; 

        // Valid User Read
        addr_i <= 32'h0000_0020; rwx <= 3'b100; prm <= 1'b0; 
        #20; 

        // FAULT User Write
        addr_i <= 32'h0000_0020; rwx <= 3'b010; prm <= 1'b0; 
        #20;  

        // --- Testing Range 2 (0x100 - 0x200) ---
        // Valid Supv Read
        addr_i <= 32'h0000_0150; rwx <= 3'b100; prm <= 1'b1; 
        #20;  

        // FAULT User Read
        addr_i <= 32'h0000_0150; rwx <= 3'b100; prm <= 1'b0; 
        #20;  

        // --- Testing Non-Range Address (NRA) ---
        // Out of Bounds Check
        addr_i <= 32'h0000_00A0; rwx <= 3'b100; prm <= 1'b1; 
        #20;  

        #20 $finish;
    end

    // ==========================================
    // Monitoring (Expanded Style)
    // ==========================================
    initial begin
        $monitor("Time %4t: rst=%b cfg=%b rwcfg=%b prm=%b rwx=%b m_id=%h FSM=%b | addr_i=%h cfg_adr=%h cfg_dat=%h | data_o=%h | IN_RANGE=%b | NRA=%b | FLT=%b", 
                  $time, rst, cfg, rwcfg, prm, rwx, master_id, dut.state, addr_i, config_addr, config_data, data_o, dut.in_range, dut.nra, dut.prot_flt);
    end

endmodule