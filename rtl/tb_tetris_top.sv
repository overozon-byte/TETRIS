`timescale 1ns / 1ps
module tb_tetris_top;
    reg clk = 0, reset_btn = 0, left_btn = 0, right_btn = 0, down_btn = 0;
    always #5 clk = ~clk;
    wire hs, vs, audio, over;
    wire [7:0] rgb;
    tetris_top #(.DROP_CYCLES(2500), .DEBOUNCE_CYCLES(4)) dut (
        .clk(clk), .btn_reset(reset_btn), .btn_left(left_btn), .btn_right(right_btn),
        .btn_down(down_btn), .ps2_clk(1'b1), .ps2_data(1'b1),
        .hsync(hs), .vsync(vs), .audio_out(audio),
        .game_over(over), .vga_r(rgb[7:5]), .vga_g(rgb[4:2]), .vga_b(rgb[1:0])
    );
    // При моделировании ускоряем звуковой таймер вместе с таймером падения.
    defparam dut.game.u_sound.halfper3 = 16;
    integer audio_edges = 0;
    always @(posedge audio) audio_edges = audio_edges + 1;

    function [7:0] palette(input reg [3:0] c);
        case (c)
            0: palette=0;     1: palette=8'he0; 2: palette=8'h03;
            3: palette=8'h1c; 4: palette=8'hfc; 5: palette=8'h1f;
            6: palette=8'he3; 7: palette=8'hff; 8: palette=8'hec;
            default: palette=8'hxx;
        endcase
    endfunction

    integer x, y, start_col, min_offset, k, blocks, col, row;
    reg [7:0] expected;
    initial begin
        wait (dut.game.u_field.piece_active === 1'b1);

        if (over !== 0) $fatal(1,"Startup");
        start_col = dut.game.u_field.cur_col;
        // Отходим от ближайшей стенки, затем возвращаемся в исходный столбец.
        @(negedge dut.game_clk);
        if (start_col < 12) right_btn = 1; else left_btn = 1;
        repeat (12) @(negedge dut.game_clk);
        if (dut.game.u_field.cur_col !== start_col + (start_col < 12 ? 1 : -1))
            $fatal(1,"First button step");
        right_btn=0; left_btn=0;
        repeat (12) @(negedge dut.game_clk);
        if (start_col < 12) left_btn=1; else right_btn=1;
        repeat (12) @(negedge dut.game_clk);
        if (dut.game.u_field.cur_col !== start_col) $fatal(1,"Return button step");
        right_btn=0; left_btn=0; down_btn=1;
        wait (dut.game.ctrl == 2'b11 && dut.game.u_field.tick_cnt == 0);
        @(negedge dut.game_clk);
        @(negedge dut.game_clk);
        if (dut.game.u_field.tick_cnt !== 1249) $fatal(1,"Accelerated drop interval");
        down_btn=0;
        wait (dut.game.u_field.cur_row == 12);
        // Останавливаем падение только на время сравнения пикселей со статическим образцом.
        // К первому VSYNC нажатия кнопок уже должны были сдвинуть фигуру.
        force dut.game.u_field.tick_cnt = 100;
        while (dut.scan.u_sync.h_cnt != 0 || dut.scan.u_sync.v_cnt != 0)
            @(negedge dut.pixel_clk);
        blocks=0;
        for (y=0; y<525; y=y+1) begin
            for (x=0; x<800; x=x+1) begin
                expected=0;
                if (y<480 && x>=200 && x<440) begin
                    col=(x-200)/10;
                    row=y/10;
                    if (dut.col !== col || dut.row !== row) $fatal(1,"Cell address");
                    if (col==0 || col==23) expected=palette(8);
                    for (k=0; k<4; k=k+1)
                        if (dut.game.u_field.cur_row + dut.game.u_field.cur_shape_row[k] == row+4 &&
                            dut.game.u_field.cur_col + dut.game.u_field.cur_shape_col[k] == col) begin
                            expected=palette(dut.game.u_field.cur_color);
                            blocks=blocks+1;
                        end
                end
                @(posedge dut.pixel_clk); #1;
                if (rgb !== expected || hs !== !(x>=656 && x<752) ||
                    vs !== !(y>=490 && y<492)) $fatal(1,"VGA mismatch at %d,%d",x,y);
                @(negedge dut.pixel_clk);
            end
        end
        if (blocks != 400 || audio_edges == 0) $fatal(1,"Piece or audio missing");
        release dut.game.u_field.tick_cnt;
        reset_btn=1;
        repeat (12) @(negedge dut.game_clk);
        if (dut.game.u_field.piece_active !== 0 || over !== 0) $fatal(1,"Button reset");
        reset_btn=0;
        wait (dut.game.u_field.piece_active === 1'b1);

        for (y=0; y<52; y=y+1) for (x=1; x<23; x=x+1)
            if (dut.game.u_field.field[y*32+x] !== 0) $fatal(1,"Reset left occupied cell");
        // Двигаемся к левой стенке. Занятые клетки стенки должны остановить все четыре блока.
        for (x=0; x<24; x=x+1) begin
            @(negedge dut.game_clk); left_btn=1;
            repeat (12) @(negedge dut.game_clk); left_btn=0;
            repeat (12) @(negedge dut.game_clk);
        end
        min_offset=3;
        for (x=0; x<4; x=x+1)
            if (dut.game.u_field.cur_shape_col[x] < min_offset)
                min_offset=dut.game.u_field.cur_shape_col[x];
        if (dut.game.u_field.cur_col + min_offset !== 1) $fatal(1,"Wall collision");

        // Ускоряем только счётчик падения, чтобы фигуры заполнили поле.
        force dut.game.u_field.tick_cnt = 0;
        wait (dut.game.sound_ctrl == 2'b01);
        if (dut.game.u_field.state != dut.game.u_field.ST_LOCK) $fatal(1,"Unexpected landing tone");
        // Даём следующей фигуре сразу сделать первый шаг, затем останавливаем падение
        // на время проверки сигнала 400 Гц на звуковом выходе.
        wait (dut.game.u_field.piece_active == 0);
        wait (dut.game.u_field.piece_active && dut.game.u_field.cur_row == 1);
        force dut.game.u_field.tick_cnt = 100;
        repeat (7800) @(negedge dut.game_clk);
        if (dut.game.u_sound.tone !== 1 || audio !== 0) $fatal(1,"Landing tone interrupted");
        repeat (32) @(negedge dut.game_clk);
        if (audio !== 1) $fatal(1,"Missing 400 Hz edge");
        $display("LANDING_AUDIO_PASS");
        force dut.game.u_field.tick_cnt = 0;
        wait (over === 1'b1);
        release dut.game.u_field.tick_cnt;
        repeat (12) @(negedge dut.game_clk);
        if (over !== 1 || dut.game.u_field.piece_active !== 0) $fatal(1,"Game over latch");
        reset_btn=1;
        repeat (12) @(negedge dut.game_clk);
        if (over !== 0) $fatal(1,"Game over reset");
        $display("TETRIS_SIM_PASS pixels=420000 piece_pixels=%0d audio_edges=%0d",blocks,audio_edges);
        $finish;
    end
    initial begin
        #50_000_000;
        $fatal(1,"Timeout");
    end
endmodule


