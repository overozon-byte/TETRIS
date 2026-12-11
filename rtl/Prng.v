`timescale 1ns / 1ps

module prng (
    input clk,
    input reset,
    output [15:0] rnd
);

    reg [15:0] lfsr;

    wire fb = lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10];

    always @(posedge clk) begin
        if (reset)
            lfsr <= 16'h666F;
        else
            lfsr <= {lfsr[14:0], fb};
    end

    assign rnd = lfsr;

endmodule