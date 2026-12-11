`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////

module Sound_Module#(
parameter [24:0] duration = 25'd30_000_000, // 0,3 с при тактовой частоте 100 МГц
parameter [18:0] halfper1 = 19'd125_000, // 400 Гц
parameter [18:0] halfper2 = 19'd250_000, // 200 Гц
parameter [18:0] halfper3 = 19'd500_000 // 100 Гц
)
(clk,reset,ctrl,audio_out);
input wire clk,reset;
input wire [1:0] ctrl;
output wire audio_out;



// Обнаружение начала звуковой команды ctrl
reg [1:0] ctrl_prev;
always @(posedge clk) begin
    if (reset) ctrl_prev <= 2'b00;
    else ctrl_prev <= ctrl;
end
wire start = (ctrl != ctrl_prev) && (ctrl != 2'b00);


// Флаг воспроизведения звука
reg [24:0] cnt;
reg playing;
reg [1:0] tone;
always @(posedge clk) begin
    if (reset) begin // Сброс
        playing <= 1'b0;
        tone <= 2'b0;
        end 
    else if (start) begin // Поступила команда запуска звука
        playing <= 1'b1;
        tone <= ctrl; 
        end 
    else if (playing && cnt == duration) begin // Истекло время звучания
        playing <= 1'b0;
        end 
end

// Счётчик длительности звука
always @(posedge clk) begin
    if (reset || !playing || start || cnt == duration) begin // Сброс счётчика
        cnt <= 25'd0;
        end 
    else if (playing) begin 
        cnt <= cnt + 1'b1; // Увеличение счётчика
        end 
end   
    
    
    
// Выбор полупериода тона
wire [18:0] half_period =
        (tone == 2'b01) ? halfper1 : // 400 Гц
        (tone == 2'b10) ? halfper2 : // 200 Гц
        halfper3; // 100 Гц

// Генерация звукового сигнала
reg [18:0] tone_cnt;
reg tone_out;

// Счётчик полупериода
always @(posedge clk) begin
    if (reset || !playing || start ||tone_cnt == half_period - 1'b1) begin
        tone_cnt <= 19'd0;
        end
    else 
        tone_cnt <= tone_cnt + 1'b1;
end

// Переключение уровня звукового сигнала
always @(posedge clk) begin
    if (reset || !playing || start) begin
        tone_out <= 1'b0;
        end
    else if (tone_cnt == half_period - 1'b1)
        tone_out <= ~tone_out;
end

assign audio_out = tone_out;




always @(posedge clk) begin
    if (ctrl != ctrl_prev) begin
        $display("[DUT-CHG t=%0t] ctrl=%b -> ctrl_prev(old)=%b start=%b",
                 $time, ctrl, ctrl_prev, start);
    end
end

always @(posedge clk) begin
    if (start)
        $display("[DUT-START t=%0t] playing(before)=%b ctrl=%b ctrl_prev=%b",
                 $time, playing, ctrl, ctrl_prev);
end
endmodule