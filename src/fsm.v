module fsm(
    input wire clk, rst,
    input wire cfg,
    input wire strb,
    output reg [1:0]state,
    output reg [1:0]old_state
);

    // 00 - RESERVED
    // 01 - LOAD/NOT CONFIG AND ADDR IN
    // 10 - RES/OUTPUT CHECKS AND RESULTS, ALSO CFG RW
    // 11 - RESERVED

    //localparam [1:0]CLR_INT = 2'b00; // clear interrupt
    localparam [1:0]LOAD = 2'b01;
    localparam [1:0]RES  = 2'b10; 

    reg [1:0]next_state = 2'b10;

    always@(posedge clk or negedge rst) begin
        if(~rst) begin
            state <= 2'b10;
            old_state <= 2'b10;
        end

        else begin
            old_state = state;
            state <= next_state;
        end
    end

    always@(*) begin
        case(state)
            LOAD: next_state = RES;
            RES : begin 
                    if(cfg) next_state = RES; 
                    else if(strb) next_state = LOAD;
                    else next_state = RES; 
            end
            default: next_state = RES;
        endcase
    end

endmodule