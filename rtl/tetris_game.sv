`timescale 1ns / 1ps

module tetris_game #(
    parameter DEBOUNCE_CYCLES = 62_500,
    parameter DROP_CYCLES = 3_125_000
)(
    input wire power_reset,
    input  wire clk,         // тактовая частота игры 6,25 МГц
    input  wire btn_reset,   // кнопка сброса
    input  wire btn_left,    // кнопка "влево"
    input  wire btn_right,   // кнопка "вправо"
    input  wire btn_down,    // кнопка "ускорить падение"

    output wire audio_out,   // на динамик/пищалку

    // Координаты и цвет клетки для VGA
    input  wire [4:0] vga_col,
    input  wire [5:0] vga_row,
    output wire [3:0] vga_color,

    output wire game_over
);

    // ---------------------------------------------------------------
    // 1. Сброс активен, пока удерживается кнопка.
    // Уровни кнопок движения и падения сохраняются до отпускания.
    // Код 11 остаётся активным, пока удерживается кнопка быстрого падения.
    // ---------------------------------------------------------------
    wire button_reset;
    wire sys_reset = power_reset || button_reset;
    Button_Debouncer #(.DEBOUNCE_TIME(DEBOUNCE_CYCLES)) deb_reset (
        .clk(clk), .reset(power_reset),   // фильтр кнопки сброса использует начальный сброс питания
        .btn_in(btn_reset),
        .btn_pulse(), .btn_level(button_reset)
    );

    wire left_lvl, right_lvl, down_lvl;
    Button_Debouncer #(.DEBOUNCE_TIME(DEBOUNCE_CYCLES)) deb_left (
        .clk(clk), .reset(sys_reset), .btn_in(btn_left),
        .btn_pulse(), .btn_level(left_lvl)
    );
    Button_Debouncer #(.DEBOUNCE_TIME(DEBOUNCE_CYCLES)) deb_right (
        .clk(clk), .reset(sys_reset), .btn_in(btn_right),
        .btn_pulse(), .btn_level(right_lvl)
    );
    Button_Debouncer #(.DEBOUNCE_TIME(DEBOUNCE_CYCLES)) deb_down (
        .clk(clk), .reset(sys_reset), .btn_in(btn_down),
        .btn_pulse(), .btn_level(down_lvl)
    );

    // Двухбитный код управления полем. Приоритет у быстрого падения,
    // затем у движения влево и вправо.
    wire [1:0] ctrl = down_lvl  ? 2'b11 :
                      left_lvl  ? 2'b01 :
                      right_lvl ? 2'b10 :
                                  2'b00;

    // ---------------------------------------------------------------
    // 2. Генератор случайных чисел - один на всех
    // ---------------------------------------------------------------
    wire [15:0] rnd;
    prng u_prng (
        .clk(clk), .reset(sys_reset), .rnd(rnd)
    );

    // ---------------------------------------------------------------
    // 3. Генератор фигур <-> игровое поле
    // ---------------------------------------------------------------
    wire gen_req;
    wire [2:0] gen_piece_type;
    wire [3:0] gen_piece_color;
    wire [1:0] gen_shape_row [0:3];
    wire [1:0] gen_shape_col [0:3];

    shape_gen u_gen (
        .clk(clk), .reset(sys_reset),
        .next_piece_req(gen_req),
        .rnd(rnd),
        .piece_type(gen_piece_type),
        .piece_color(gen_piece_color),
        .shape_row(gen_shape_row),
        .shape_col(gen_shape_col)
    );

    wire [1:0] sound_ctrl;

    playfield #(.TICK_DIV(DROP_CYCLES)) u_field (
        .clk(clk), .reset(sys_reset),
        .ctrl(ctrl),
        .rnd(rnd),

        .vga_col(vga_col), .vga_row(vga_row), .vga_color(vga_color),

        .sound_ctrl(sound_ctrl),

        .gen_req(gen_req),
        .gen_piece_type(gen_piece_type),
        .gen_piece_color(gen_piece_color),
        .gen_shape_row(gen_shape_row),
        .gen_shape_col(gen_shape_col),

        .game_over(game_over)
    );

    // Длительности заданы в тактах игровой частоты 6,25 МГц.
    Sound_Module #(.duration(1_875_000), .halfper1(7813),
                   .halfper2(15625), .halfper3(31250)) u_sound (
        .clk(clk), .reset(sys_reset),
        .ctrl(sound_ctrl),
        .audio_out(audio_out)
    );

endmodule

