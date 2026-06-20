module en_register #(
    parameter no_bits = 32
    )(
    input wire clk, rst,
    input wire [no_bits-1:0]data_i,
    input wire rd, wr,
    input wire enable,
    output wire [no_bits-1:0]data_o,
    output wire [no_bits-1:0]dalways_o
);

    reg [no_bits-1:0]data = {no_bits{1'b0}};

    wire rd_enabled = rd & enable;
    wire wr_enabled = wr & enable;

    always@(posedge clk or negedge rst) begin
        if(~rst) begin
            data <= {no_bits{1'b0}};
        end
        else begin
            if(wr_enabled) begin
                data <= data_i;
            end
        end
    end

    tri_state_buffer #(.no_bits(no_bits)) 
    out(
        .data_i(data),
        .enable(rd_enabled),
        .data_o(data_o)
    );

    assign dalways_o = data;

endmodule