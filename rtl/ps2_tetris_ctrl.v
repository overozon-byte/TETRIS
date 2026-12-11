`timescale 1ns / 1ps

module ps2_tetris_ctrl (
    input  wire clk,       // game_clk (6.25 МГц)
    input  wire reset,     // power_reset (активный 1)
    input  wire ps2_clk,   // линия тактирования PS/2
    input  wire ps2_data,  // линия данных PS/2

    output reg  key_left,  // 1, пока нажата стрелка влево
    output reg  key_right, // 1, пока нажата стрелка вправо
    output reg  key_down,  // 1, пока нажата стрелка вниз
    output reg  key_reset  // 1, пока нажата клавиша R
);

    // 1. Синхронизация входных сигналов PS/2 (защита от метастабильности)
    (* ASYNC_REG = "TRUE" *) reg [1:0] ps2_clk_sync;
    (* ASYNC_REG = "TRUE" *) reg [1:0] ps2_data_sync;

    always @(posedge clk) begin
        if (reset) begin
            ps2_clk_sync  <= 2'b11;
            ps2_data_sync <= 2'b11;
        end else begin
            ps2_clk_sync  <= {ps2_clk_sync[0],  ps2_clk};
            ps2_data_sync <= {ps2_data_sync[0], ps2_data};
        end
    end

    // 2. Цифровой фильтр дребезга для ps2_clk (8 тактов ~ 1.28 мкс при 6.25 МГц)
    reg [7:0] clk_filter;
    reg       ps2_clk_clean;
    reg       ps2_clk_prev;

    always @(posedge clk) begin
        if (reset) begin
            clk_filter    <= 8'hFF;
            ps2_clk_clean <= 1'b1;
            ps2_clk_prev  <= 1'b1;
        end else begin
            clk_filter   <= {clk_filter[6:0], ps2_clk_sync[1]};
            ps2_clk_prev <= ps2_clk_clean;

            if (clk_filter == 8'h00)
                ps2_clk_clean <= 1'b0;
            else if (clk_filter == 8'hFF)
                ps2_clk_clean <= 1'b1;
        end
    end

    wire ps2_clk_fall = ps2_clk_prev & ~ps2_clk_clean;
    wire ps2_data_in  = ps2_data_sync[1];

    // 3. Приемник 11-битного кадра PS/2 (1 старт, 8 бит данных, чётность, 1 стоп)
    reg [3:0]  bit_cnt;
    reg [10:0] shift_reg;
    reg [13:0] timeout_cnt;

    reg [7:0]  rx_data;
    reg        rx_valid;

    wire parity_ok = ((^shift_reg[9:2]) ^ shift_reg[10]) == 1'b1; // нечетный паритет

    always @(posedge clk) begin
        if (reset) begin
            bit_cnt     <= 4'd0;
            shift_reg   <= 11'h7FF;
            timeout_cnt <= 14'd0;
            rx_data     <= 8'h00;
            rx_valid    <= 1'b0;
        end else begin
            rx_valid <= 1'b0;

            if (ps2_clk_fall) begin
                timeout_cnt <= 14'd0;

                if (bit_cnt == 4'd0) begin
                    // Ожидание старт-бита (0)
                    if (ps2_data_in == 1'b0) begin
                        shift_reg <= {ps2_data_in, shift_reg[10:1]};
                        bit_cnt   <= 4'd1;
                    end
                end else if (bit_cnt < 4'd10) begin
                    // Прием бит данных D0..D7 и бит четности
                    shift_reg <= {ps2_data_in, shift_reg[10:1]};
                    bit_cnt   <= bit_cnt + 4'd1;
                end else begin
                    // bit_cnt == 10: пришел стоп-бит (1)
                    if (shift_reg[1] == 1'b0 && ps2_data_in == 1'b1 && parity_ok) begin
                        rx_data  <= shift_reg[9:2];
                        rx_valid <= 1'b1;
                    end
                    bit_cnt <= 4'd0;
                end
            end else if (bit_cnt != 4'd0) begin
                // Защита от зависания при обрыве (~2.56 мс при 6.25 МГц)
                if (timeout_cnt == 14'd16000) begin
                    bit_cnt     <= 4'd0;
                    timeout_cnt <= 14'd0;
                end else begin
                    timeout_cnt <= timeout_cnt + 14'd1;
                end
            end else begin
                timeout_cnt <= 14'd0;
            end
        end
    end

    // 4. Декодер скан-кодов
    //    Влево:  E0 6B / E0 F0 6B
    //    Вправо: E0 74 / E0 F0 74
    //    Вниз:   E0 72 / E0 F0 72
    //    R:      2D    / F0 2D
    reg is_extended;
    reg is_break;

    always @(posedge clk) begin
        if (reset) begin
            is_extended <= 1'b0;
            is_break    <= 1'b0;
            key_left    <= 1'b0;
            key_right   <= 1'b0;
            key_down    <= 1'b0;
            key_reset   <= 1'b0;
        end else if (rx_valid) begin
            if (rx_data == 8'hE0) begin
                is_extended <= 1'b1;
            end else if (rx_data == 8'hF0) begin
                is_break <= 1'b1;
            end else begin
                case ({is_extended, rx_data})
                    {1'b1, 8'h6B}: key_left  <= ~is_break; // Стрелка влево
                    {1'b1, 8'h74}: key_right <= ~is_break; // Стрелка вправо
                    {1'b1, 8'h72}: key_down  <= ~is_break; // Стрелка вниз
                    {1'b0, 8'h2D}: key_reset <= ~is_break; // Клавиша R
                    default: ;
                endcase
                is_extended <= 1'b0;
                is_break    <= 1'b0;
            end
        end
    end

endmodule