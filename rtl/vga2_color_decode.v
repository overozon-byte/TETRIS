`timescale 1ns / 1ps

module vga2_color_decode (
    input  wire [2:0] color,
    output wire [2:0] r,
    output wire [2:0] g,
    output wire [1:0] b
);
    reg [7:0] rgb;
    assign {r, g, b} = rgb;

    always @(*) begin
        case (color)
            3'b000: rgb = 8'b111_011_00; // Оранжевый
            3'b001: rgb = 8'b111_000_00; // Красный
            3'b010: rgb = 8'b000_000_11; // Синий
            3'b011: rgb = 8'b000_111_00; // Зелёный
            3'b100: rgb = 8'b111_111_00; // Жёлтый
            3'b101: rgb = 8'b000_111_11; // Голубой
            3'b110: rgb = 8'b111_000_11; // Пурпурный
            3'b111: rgb = 8'b111_111_11; // Белый
            default: rgb = 8'b000_000_00;
        endcase
    end
endmodule
