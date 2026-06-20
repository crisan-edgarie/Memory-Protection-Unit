`timescale 1ns / 1ps

module tb_mpu_comprehensive();

    localparam no_bits = 32;

    // ==========================================
    // --- Inputs to MPU ---
    // ==========================================
    reg clk = 1'b0;
    reg rst = 1'b0;
    reg strb = 1'b0; 
    reg [3:0] master_id = 4'b0;
    reg [2:0] rwx = 3'b000;
    reg [1:0] scrt_lvl = 2'b10; // 00=NS, 01=Debug, 10=Secure
    
    // FIX: Default idle to 0, not Z, to prevent X-propagation in CSA adders
    reg [no_bits-1:0] addr_i = 32'h0;
    
    reg cfg = 1'b0;
    reg rwcfg = 1'b0;
    reg [no_bits-1:0] config_addr = 32'h0;
    reg [no_bits-1:0] config_data = 32'h0;
    reg prm = 1'b0;

    // ==========================================
    // --- Outputs from MPU ---
    // ==========================================
    wire [no_bits-1:0] addr_o;
    wire valid_o; 
    wire mpu_addr_err_int;
    wire mpu_prot_err_int;
    tri  [no_bits-1:0] data_o;
    wire [no_bits-1:0] flt_addr_o;
    wire [no_bits-1:0] flt_sts_o;

    // ==========================================
    // Clock Generation (10ns Period)
    // ==========================================
    always #5 clk = ~clk;

    // ==========================================
    // Device Under Test (DUT)
    // ==========================================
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

    // ==========================================
    // Event-Driven Hardware Monitors
    // ==========================================
    always @(posedge mpu_prot_err_int) $display("    [HW EVENT @ %0t] -> Protection Fault Asserted!", $time);
    always @(negedge mpu_prot_err_int) $display("    [HW EVENT @ %0t] -> Protection Fault Cleared!", $time);
    always @(posedge mpu_addr_err_int) $display("    [HW EVENT @ %0t] -> Address Fault Asserted!", $time);
    always @(negedge mpu_addr_err_int) $display("    [HW EVENT @ %0t] -> Address Fault Cleared!", $time);

    // ==========================================
    // Helper Tasks for Clean, Synchronous Execution
    // ==========================================
    
    // Task: Configure a Register (Synchronous)
    task write_cfg(input [31:0] addr, input [31:0] data);
        begin
            @(posedge clk);
            #1; // Post-edge delay for realistic propagation
            config_addr <= addr; config_data <= data;
            cfg <= 1'b1; rwcfg <= 1'b1;
            
            @(posedge clk);
            #1; // Hold until next clock latches the data
            cfg = 1'b0; rwcfg = 1'b0;
            config_addr = 32'h0; config_data = 32'h0;
        end
    endtask

    // Task: Perform Memory Access & Print Outputs
    task do_access(
        input string test_name, 
        input [31:0] addr, 
        input [3:0]  m_id, 
        input [1:0]  scrt, 
        input [2:0]  rw_x, 
        input        priv
    );
        begin
            $display("\n--- [TEST] %s ---", test_name);
            
            // 1. Sync to clock before applying bus signals
            @(posedge clk);
            #1; 
            strb = 1'b1;
            addr_i = addr;
            master_id = m_id;
            scrt_lvl = scrt;
            rwx = rw_x;
            prm = priv;
            
            // 2. FSM Execution
            @(posedge clk); // Clock 1: FSM transitions RES -> LOAD 
            // FSM transitions LOAD -> RES (cycle_o goes HIGH)
        @(posedge clk); 
        #1; 
        
        // Print the combinational bus outputs immediately
        $display("    [BUS OUTPUTS] valid_o: %b | addr_o: %08X | data_o: %08X", valid_o, addr_o, data_o);
        
        // Wait one more clock edge for the 'iraw' register to latch the fault
        @(posedge clk);
        #1;
        
        // Now print the sequential fault outputs
        $display("    [FLT OUTPUTS] prot_err: %b | addr_err: %b | flt_addr: %08X | flt_sts: %08X", 
                 mpu_prot_err_int, mpu_addr_err_int, flt_addr_o, flt_sts_o);
            
            // 4. Cleanup Bus synchronously
            @(posedge clk); 
            #1;
            strb = 1'b0;
            addr_i = 32'h0; // Grounded to prevent 'Z' states
            rwx = 3'b000;
            prm = 1'b1;
        end
    endtask

    // ==========================================
    // Main Simulation Sequence
    // ==========================================
    initial begin
        $dumpfile("mpu_comprehensive.vcd");
        $dumpvars(0, tb_mpu_comprehensive);

        $display("=====================================================");
        $display("      MPU IEEE VERIFICATION SEQUENCE INITIATED       ");
        $display("=====================================================");

        // ----------------------------------------------------
        // PHASE 1: Asynchronous Reset
        // ----------------------------------------------------
        $display("\n[PHASE 1] System Reset");
        rst = 1'b0; strb = 1'b0; cfg = 1'b0; rwcfg = 1'b0;
        master_id = 4'b0; scrt_lvl = 2'b10; rwx = 3'b000; prm = 1'b1;
        #20 rst = 1'b1;

        // ----------------------------------------------------
        // PHASE 2: MPU Configuration
        // ----------------------------------------------------
        $display("\n[PHASE 2] MPU Configuration via Config Bus");
        
        $display("    -> Enabling Interrupts (Writing 0x03 to 0x08)");
        write_cfg(32'h0000_0008, 32'h0000_0003);

        $display("    -> Programming Range 1 (0x10 to 0x40)");
        $display("       Policy: M1:M0 Secure, Debug, Supv RW, User R");
        write_cfg(32'h0000_0018, 32'h0000_0C74); // MPPA
        write_cfg(32'h0000_001C, 32'h0000_0010); // Start Address
        write_cfg(32'h0000_0020, 32'h0000_0040); // End Address

        $display("    -> Programming Range 2 (0x100 to 0x200)");
        $display("       Policy: M2:M1,  Non-Secure Allowed, No Debug, Supv RWX, User None");
        write_cfg(32'h0000_0024, 32'h0000_18B8); // MPPA
        write_cfg(32'h0000_0028, 32'h0000_0100); // Start Address
        write_cfg(32'h0000_002C, 32'h0000_0200); // End Address

        // ----------------------------------------------------
        // PHASE 3: Execution Verification
        // ----------------------------------------------------
        $display("\n=====================================================");
        $display("                 EXECUTION TESTING                   ");
        $display("=====================================================");

        do_access("Valid Access: Secure Supervisor Read on Range 1", 
                  32'h0000_0020, 4'd1, 2'b10, 3'b100, 1'b1);

        do_access("Valid Access: Non-Secure Supervisor Read on Range 2 (NS allowed)", 
                  32'h0000_0150, 4'd1, 2'b00, 3'b100, 1'b1);

        do_access("Security Fault: Non-Secure Supervisor Master Read on Secure Range 1", 
                  32'h0000_0020, 4'd1, 2'b00, 3'b100, 1'b1);

        // ----------------------------------------------------
        // PHASE 4: Fault Clearing & Slow ISR Simulation
        // ----------------------------------------------------
        $display("\n=====================================================");
        $display("          INTERRUPT SERVICE ROUTINE TESTING          ");
        $display("=====================================================");
        
        $display("\n[ISR DELAY] Simulating slow CPU context switch (100 Clock Cycles)...");
        repeat (100) @(posedge clk); 
        
        $display("\n[ISR ACTION] CPU Writing to FLTCLR (Index 63 -> 0xFC) to clear fault");
        write_cfg(32'h0000_00FC, 32'h0000_0001);

        // ----------------------------------------------------
        // PHASE 5: Privilege & AID Fault Testing
        // ----------------------------------------------------
        $display("\n=====================================================");
        $display("          PRIVILEGE & AID FAULT TESTING              ");
        $display("=====================================================");

        do_access("Privilege Fault: User Write on Read-Only Range 1", 
                  32'h0000_0020, 4'd1, 2'b10, 3'b010, 1'b0);
        
        //$display("    -> Clearing User Privilege Fault...");
        //write_cfg(32'h0000_00FC, 32'h0000_0001);

        // NOTE: If this silently blocks valid_o without asserting an interrupt, 
        // that matches your internal AID logic when 'assume_allowed' = 1.
        do_access("AID Fault: Master ID 3 Accessing Range 1 (Only ID 0/1 Allowed)", 
                  32'h0000_0020, 4'd3, 2'b10, 3'b100, 1'b1);

        $display("    -> Clearing Master ID Fault...");
        write_cfg(32'h0000_00FC, 32'h0000_0001);

        // ----------------------------------------------------
        // PHASE 6: Software Forced Interrupts
        // ----------------------------------------------------
        $display("\n=====================================================");
        $display("             SOFTWARE FORCED INTERRUPTS              ");
        $display("=====================================================");
        
        $display("\n[TEST] CPU Forces Address Error Interrupt via IRAWSTAT (Index 2 -> 0x08)");
        write_cfg(32'h0000_0008, 32'h0000_0002);
        
        $display("\n[TEST] Clearing Forced Address Error Interrupt...");
        write_cfg(32'h0000_00FC, 32'h0000_0001);

        $display("\n=====================================================");
        $display("              SIMULATION COMPLETE                    ");
        $display("=====================================================");
        
        repeat (10) @(posedge clk);
        $finish;
    end

endmodule