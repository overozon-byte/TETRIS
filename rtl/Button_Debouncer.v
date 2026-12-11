`timescale 1ns / 1ps

module Button_Debouncer #(
    parameter DEBOUNCE_TIME = 1_000_000 // 10 мс при 100 МГц
)(
    input  wire clk,
    input  wire reset,
    input  wire btn_in,
    output wire btn_pulse, // 1 такт при нажатии
    output wire btn_level  // устойчивый уровень кнопки
);
    // 1. Двухтриггерный синхронизатор (защита от метастабильности)
    (* ASYNC_REG = "TRUE" *) reg [1:0] sync;
    always @(posedge clk) begin
        if (reset) sync <= 2'b00;
        else       sync <= {sync[0], btn_in};
    end

    // 2. Счётчик стабильности для подавления дребезга
    reg [19:0] cnt;
    reg        btn_stable;
    always @(posedge clk) begin
        if (reset) begin
            cnt <= 0;
            btn_stable <= 1'b0;
        end else begin
            if (sync[1] == btn_stable) begin
                cnt <= 0; // сигнал совпал с текущим стабильным - сбрасываем счётчик
            end else if (cnt == DEBOUNCE_TIME - 1) begin
                btn_stable <= sync[1]; // сигнал держится 10 мс - фиксируем новое состояние
                cnt <= 0;
            end else begin
                cnt <= cnt + 1'b1;
            end
        end
    end

    // 3. Детектор переднего фронта
    reg btn_stable_prev;
    always @(posedge clk) begin
        if (reset) btn_stable_prev <= 1'b0;
        else       btn_stable_prev <= btn_stable;
    end

    // Импульс только в момент перехода 0 -> 1
    assign btn_pulse = btn_stable & ~btn_stable_prev;

    assign btn_level = btn_stable;
endmodule
