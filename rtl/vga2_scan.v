`timescale 1ns / 1ps

module vga2_scan (
    input  wire       clk,
    input  wire       rst,
    output reg        hsync,
    output reg        vsync,
    output wire [2:0] vga_r,
    output wire [2:0] vga_g,
    output wire [1:0] vga_b,
    output reg [4:0] tile_col,
    output reg [5:0] tile_row,
    input wire [3:0] tile_color
);
    localparam integer GRID_X = 200;
    localparam integer GRID_COLS = 24;
    localparam integer GRID_ROWS = 48;
    localparam integer TILE_SIZE = 10;
    localparam integer GRID_X_END = GRID_X + GRID_COLS * TILE_SIZE - 1;
    localparam integer GRID_Y_END = GRID_ROWS * TILE_SIZE - 1;

    wire hsync_scan, vsync_scan, de;
    wire [11:0] x, y;
    vga_sync u_sync (
        .pix_clk (clk),
        .rst     (rst),
        .pix_en  (1'b1),
        .hsync   (hsync_scan),
        .vsync   (vsync_scan),
        .de      (de),
        .x       (x),
        .y       (y)
    );

    wire in_grid = de && (x >= GRID_X) && (x <= GRID_X_END) && (y <= GRID_Y_END);
`ifdef TETRIS_ILA
    // Сигнал захватывается вместе с пикселем. У кодов стены (8) и пустой клетки (0) младшие биты равны 000.
    (* MARK_DEBUG = "TRUE" *) reg ila_piece_pixel;
    always @(posedge clk)
        ila_piece_pixel <= !rst && in_grid && tile_color[2:0] != 0;
`endif
    reg [3:0] tile_x, tile_y;



    // Считаем координаты клеток без деления при выводе пикселей.
    always @(posedge clk) begin
        if (rst) begin
            tile_x   <= 4'd0;
            tile_y   <= 4'd0;
            tile_col <= 5'd0;
            tile_row <= 6'd0;
        end else if (in_grid) begin
            if (x == GRID_X_END) begin
                tile_x   <= 4'd0;
                tile_col <= 5'd0;
                if (y == GRID_Y_END) begin
                    tile_y   <= 4'd0;
                    tile_row <= 6'd0;
                end else if (tile_y == TILE_SIZE - 1) begin
                    tile_y   <= 4'd0;
                    tile_row <= tile_row + 1'b1;
                end else begin
                    tile_y <= tile_y + 4'd1;
                end
            end else if (tile_x == TILE_SIZE - 1) begin
                tile_x   <= 4'd0;
                tile_col <= tile_col + 5'd1;
            end else begin
                tile_x <= tile_x + 4'd1;
            end
        end
    end

    wire [7:0] rgb;
    vga2_color_decode u_color (
        .color (tile_color[2:0]),
        .r     (rgb[7:5]),
        .g     (rgb[4:2]),
        .b     (rgb[1:0])
    );
    // Регистрируем RGB и синхросигналы на одном такте. Пустые клетки чёрные, стены оранжевые.
    reg [7:0] pixel;
    always @(posedge clk) begin
        hsync <= rst || hsync_scan;
        vsync <= rst || vsync_scan;
        pixel <= !rst && in_grid && tile_color != 0 ? rgb : 8'h00;
    end
    assign {vga_r, vga_g, vga_b} = pixel;
endmodule

