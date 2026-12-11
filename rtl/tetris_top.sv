`timescale 1ns / 1ps

module tetris_top #(
    parameter integer DROP_CYCLES = 3_125_000,
    parameter integer DEBOUNCE_CYCLES = 62_500
) (
    input wire clk, btn_reset, btn_left, btn_right, btn_down,
    input wire ps2_clk, ps2_data,
    output wire hsync, vsync, audio_out, game_over,
    output wire [2:0] vga_r, vga_g,
    output wire [1:0] vga_b
);
    // Тактовые частоты игры и VGA формируются общим делителем частоты 100 МГц.
    reg [3:0] divider = 0;
    always @(posedge clk) divider <= divider + 1'b1;
    wire pixel_clk;
    BUFG pixel_buffer (.I(divider[1]), .O(pixel_clk));
    reg [3:0] startup = 4'hf;
    always @(posedge pixel_clk) startup <= startup >> 1;

    wire [4:0] col;
    wire [5:0] row;
    wire [3:0] cell_color;
    wire game_clk;
    BUFG game_buffer (.I(divider[3]), .O(game_clk));
    reg [3:0] game_startup = 4'hf;
    always @(posedge game_clk) game_startup <= game_startup >> 1;

    wire ps2_reset, ps2_left, ps2_right, ps2_down;
    ps2_tetris_ctrl u_ps2 (
        .clk       (game_clk),
        .reset     (game_startup[0]),
        .ps2_clk   (ps2_clk),
        .ps2_data  (ps2_data),
        .key_left  (ps2_left),
        .key_right (ps2_right),
        .key_down  (ps2_down),
        .key_reset (ps2_reset)
    );

    tetris_game #(.DEBOUNCE_CYCLES(DEBOUNCE_CYCLES), .DROP_CYCLES(DROP_CYCLES)) game (
        .clk(game_clk), .power_reset(game_startup[0]),
        .btn_reset(btn_reset | ps2_reset),
        .btn_left(btn_left   | ps2_left),
        .btn_right(btn_right | ps2_right),
        .btn_down(btn_down   | ps2_down),
        .vga_col(col), .vga_row(row), .vga_color(cell_color),
        .audio_out(audio_out), .game_over(game_over)
    );
    vga2_scan scan (
        .clk(pixel_clk), .rst(startup[0]), .tile_col(col), .tile_row(row),
        .tile_color(cell_color), .hsync(hsync), .vsync(vsync),
        .vga_r(vga_r), .vga_g(vga_g), .vga_b(vga_b)
    );
endmodule