module en_csa #(
    parameter no_bits = 32
) (
    input wire clk, rst,
    input wire[no_bits-1:0]op1,
    input wire[no_bits-1:0]op2,
    input wire enable,
    input wire cin,
    output wire[no_bits-1:0]sum 
);

    reg [no_bits-1:0]r1 = {no_bits{1'b0}}, r2 = {no_bits{1'b0}};

    always@(posedge clk or negedge rst) begin
        if(~rst) begin
            r1 <= {no_bits{1'b0}};
            r2 <= {no_bits{1'b0}};
        end
        else begin
            if(enable) begin
                r1 <= op1;
                r2 <= op2;
            end
        end
    end

    csa #(.no_bits(no_bits)) 
    compute_sub(
        .op1(r1),
        .op2(r2),
        .cin(cin),
        .sum(sum)
    );

endmodule