module protection_check(
    input wire [31:0]mppa_data,
    input wire [2:0]rwx,
    input wire prm, // 1 supervisor, 0 user mode
    input wire [1:0]scrt_lvl, // 00 non secure, 01 debug, 10 secure, 11 reserved
    input wire enable,
    output wire flt,
    output wire [7:0]flt_status
);

    wire [2:0]umss = mppa_data[2:0]; // user mode security settings
    wire [2:0]smss = mppa_data[5:3]; // supervisor mode security settings
    wire ns        = mppa_data[7]; // non-secure
    wire emu       = mppa_data[6]; // emulator/debug

    wire flt_logic;

    wire smr_flt; // supervisor mode read fault
    wire smw_flt; // supervisor mode write fault
    wire smx_flt; // supervisor mode execute(fetch) fault

    wire umr_flt; // user mode read fault
    wire umw_flt; // user mode write fault
    wire umx_flt; // user mode execute(fetch) fault

    wire ns_flt; // non-secure access on secure range
    wire debug_flt; // debug access on secure and non-debug reange

    assign smr_flt = (rwx[2] & prm & ~smss[2]);
    assign smw_flt = (rwx[1] & prm & ~smss[1]);
    assign smx_flt = (rwx[0] & prm & ~smss[0]);

    assign umr_flt = (rwx[2] & ~prm & ~umss[2]);
    assign umw_flt = (rwx[1] & ~prm & ~umss[1]);
    assign umx_flt = (rwx[0] & ~prm & ~umss[0]);

    assign ns_flt = (~scrt_lvl[0] & ~scrt_lvl[1] & ~ns);
    assign debug_flt = (scrt_lvl[0] & ~scrt_lvl[1] & ~emu);

    assign flt_logic = ( smr_flt | smw_flt | smx_flt )  |
                       ( umr_flt | umw_flt | umx_flt) |
                       ( ns_flt  | debug_flt);

    assign flt = flt_logic & enable;

    assign flt_status = {ns_flt, debug_flt, smr_flt, smw_flt, smx_flt, umr_flt, umw_flt, umx_flt};

endmodule