module testbench();
    localparam no_bits = 32;

    reg clk = 1'b0;
    reg rst = 1'b0;
    reg strb = 1'b0;
    reg [3:0] master_id = 4'b0;
    reg [2:0] rwx = 3'b000;
    reg [1:0] scrt_lvl = 2'b10; 
    reg [no_bits-1:0] addr_i = {no_bits{1'bz}};
    
    reg cfg = 1'b0;
    reg rwcfg = 1'b0;
    reg [no_bits-1:0] config_addr = {no_bits{1'bz}};
    reg [no_bits-1:0] config_data = {no_bits{1'bz}};
    reg prm = 1'b0;

    wire [no_bits-1:0] addr_o;
    wire valid_o; 
    wire mpu_addr_err_int;
    wire mpu_prot_err_int;
    tri  [no_bits-1:0] data_o;
    wire [no_bits-1:0] flt_addr_o;
    wire [no_bits-1:0] flt_sts_o;

    always #5 clk = ~clk;

    MPU dut (
        .clk(clk), .rst(rst), .strb(strb), 
        .master_id(master_id), .rwx(rwx), .addr_i(addr_i),
        .cfg(cfg), .rwcfg(rwcfg), .config_addr(config_addr), .config_data(config_data),
        .prm(prm), .scrt_lvl(scrt_lvl),
        .addr_o(addr_o), .valid_o(valid_o), 
        .mpu_addr_err_int(mpu_addr_err_int), .mpu_prot_err_int(mpu_prot_err_int), 
        .data_o(data_o), 
        .flt_addr_o(flt_addr_o), .flt_sts_o(flt_sts_o)
    );

    initial begin
        $dumpfile("dump.vcd");
        $dumpvars(0, testbench);
    end

    // Helper task for logging bus state without bloat
    task log_status(input string op_name);
        begin
            $display("[%4t] %-12s | Addr: %h | Valid: %b | Prot_Int: %b | Addr_Int: %b | FltAddr: %h | Data_O: %h", 
                     $time, op_name, addr_i, valid_o, mpu_prot_err_int, mpu_addr_err_int, flt_addr_o, data_o);
        end
    endtask

    initial begin
        #0;
        $display("\n=======================================");
        $display("          MPU SIMULATION START         ");
        $display("=======================================\n");
        
        $display("[INIT] Resetting System...");
        rst <= 1'b0; strb <= 1'b0; cfg <= 1'b0; rwcfg <= 1'b0; prm <= 1'b0; rwx <= 3'b000;
        master_id <= 4'b0; scrt_lvl <= 2'b10;
        addr_i <= {no_bits{1'bz}}; config_addr <= {no_bits{1'bz}}; config_data <= {no_bits{1'bz}};
        
        #20 rst <= 1'b1;

        // ----------------------------------------------------
        // CONFIGURATION PHASE
        // ----------------------------------------------------
        #10;
        cfg <= 1'b1; rwcfg <= 1'b1; config_addr <= 32'h08; config_data <= 32'h0000_0003;
        $display("[CFG] Enabling Interrupts (Index 2 -> 0x08)");
        
        #10; config_addr <= 32'h18; config_data <= 32'h0000_0C74; // MPPA
        $display("[CFG] Writing Range 1 Configuration (Index 6, 7, 8 -> 0x18, 0x1C, 0x20)");
        
        #10; config_addr <= 32'h1C; config_data <= 32'h0000_0010; // Start
        #10; config_addr <= 32'h20; config_data <= 32'h0000_0040; // End

        #10; cfg <= 1'b0; rwcfg <= 1'b0; config_addr <= {no_bits{1'bz}}; config_data <= {no_bits{1'bz}};
        #20;

        // ----------------------------------------------------
        // EXECUTION & FAULT TESTING
        // ----------------------------------------------------

        $display("\n--- [TEST 1] Triggering Privilege Fault (User Write to RO) ---");
        strb <= 1'b1; addr_i <= 32'h0000_0020; master_id <= 4'd1; scrt_lvl <= 2'b10; rwx <= 3'b010; prm <= 1'b0; 
        #10;
        strb <= 1'b0; addr_i <= {no_bits{1'bz}}; 
        #20;
        rwx = 3'b000; prm = 1'b1;
        log_status("Post-Test 1");
        $display("-> Expected: Prot_Int = 1 | FltAddr = 00000020");

        $display("\n--- [TEST 2] CPU Clears the Fault (Write 1 to Index 63 -> 0xFC) ---");
        cfg <= 1'b1; rwcfg <= 1'b1; config_addr <= 32'h0000_00FC; config_data <= 32'h0000_0001;
        #20;
        cfg <= 1'b0; rwcfg <= 1'b0; config_addr <= {no_bits{1'bz}}; config_data <= {no_bits{1'bz}};
        #20;
        log_status("Post-Test 2");
        $display("-> Expected: Prot_Int drops back to 0");

        $display("\n--- [TEST 3] CPU Software Forces an Address Fault (Write to Index 2 -> 0x08) ---");
        cfg <= 1'b1; rwcfg <= 1'b1; config_addr <= 32'h0000_000C; config_data <= 32'h0000_0002;
        #20;
        cfg <= 1'b0; rwcfg <= 1'b0; config_addr <= {no_bits{1'bz}}; config_data <= {no_bits{1'bz}};
        #20;
        log_status("Post-Test 3");
        $display("-> Expected: Addr_Int = 1");

        $display("\n=======================================");
        $display("          SIMULATION COMPLETE          ");
        $display("=======================================\n");
        #20 $finish;
    end

    // ==========================================
    // Event-Driven Fault Monitoring
    // ==========================================
    always @(posedge mpu_prot_err_int) $display("[%4t] [EVENT] Protection Fault Triggered!", $time);
    always @(posedge mpu_addr_err_int) $display("[%4t] [EVENT] Address Fault Triggered!", $time);
    always @(negedge mpu_prot_err_int) $display("[%4t] [EVENT] Protection Fault Cleared!", $time);
    always @(negedge mpu_addr_err_int) $display("[%4t] [EVENT] Address Fault Cleared!", $time);

endmodule