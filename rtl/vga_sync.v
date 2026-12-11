`timescale 1ns / 1ps
//======================================================================
//  vga_sync.v
// Генератор строчной и кадровой синхронизации VGA.
// Режим 640x480. В этом проекте пиксельная частота составляет 25 МГц.
//
// Интервалы в пиксельных тактах для строки и в строках для кадра.
//   Строка: 640 видимых + 16 до импульса + 96 импульса + 48 после импульса = 800
//   Кадр: 480 видимых + 10 до импульса + 2 импульса + 33 после импульса = 525
//   Кадровая частота при 25 МГц: 25e6 / (800 * 525) = 59,52 Гц.
//
// Полярность синхросигналов задаётся параметрами H_POL и V_POL.
//    0 - отрицательная (стандарт для 640x480),
//    1 - положительная.
//======================================================================
module vga_sync #(
    parameter integer H_ACTIVE = 640,
    parameter integer H_FP     = 16,
    parameter integer H_SYNC   = 96,
    parameter integer H_BP     = 48,
    parameter integer H_POL    = 0,
    parameter integer V_ACTIVE = 480,
    parameter integer V_FP     = 10,
    parameter integer V_SYNC   = 2,
    parameter integer V_BP     = 33,
    parameter integer V_POL    = 0
) (
    input  wire        pix_clk,   // пиксельная тактовая частота
    input  wire        rst,       // синхронный сброс, активный уровень 1
    input  wire        pix_en,    // разрешение пикселя (1 такт = 1 пиксель)
    output wire        hsync,
    output wire        vsync,
    output wire        de,        // признак активной области кадра
    output wire [11:0] x,        // координата пикселя внутри строки
    output wire [11:0] y         // номер строки активной области
);

    //------------------------------------------------------------------
    // Полные размеры строки и кадра
    //------------------------------------------------------------------
    localparam integer H_TOTAL = H_ACTIVE + H_FP + H_SYNC + H_BP;  // 800
    localparam integer V_TOTAL = V_ACTIVE + V_FP + V_SYNC + V_BP;  // 525

    localparam integer H_SYNC_BEG = H_ACTIVE + H_FP;                // 656
    localparam integer H_SYNC_END = H_ACTIVE + H_FP + H_SYNC;       // 752
    localparam integer V_SYNC_BEG = V_ACTIVE + V_FP;                // 490
    localparam integer V_SYNC_END = V_ACTIVE + V_FP + V_SYNC;       // 492

    //------------------------------------------------------------------
    // Счётчики пикселей и строк
    //------------------------------------------------------------------
    reg [11:0] h_cnt;
    reg [11:0] v_cnt;
`ifdef TETRIS_ILA
    (* MARK_DEBUG = "TRUE" *) wire [$clog2(H_TOTAL)-1:0] ila_scan_x = h_cnt[$clog2(H_TOTAL)-1:0];
    (* MARK_DEBUG = "TRUE" *) wire [$clog2(V_TOTAL)-1:0] ila_scan_y = v_cnt[$clog2(V_TOTAL)-1:0];
`endif

    always @(posedge pix_clk) begin
        if (rst) begin
            h_cnt <= 12'd0;
            v_cnt <= 12'd0;
        end else if (pix_en) begin
            if (h_cnt == (H_TOTAL - 1)) begin
                h_cnt <= 12'd0;
                if (v_cnt == (V_TOTAL - 1))
                    v_cnt <= 12'd0;
                else
                    v_cnt <= v_cnt + 12'd1;
            end else begin
                h_cnt <= h_cnt + 12'd1;
            end
        end
    end

    //------------------------------------------------------------------
    // Синхросигналы и активная область
    //------------------------------------------------------------------
    wire h_sync_active = (h_cnt >= H_SYNC_BEG) && (h_cnt < H_SYNC_END);
    wire v_sync_active = (v_cnt >= V_SYNC_BEG) && (v_cnt < V_SYNC_END);

    // H_POL = 0 -> импульс отрицательный (в синхроимпульсе 0)
    assign hsync = (H_POL != 0) ? h_sync_active  : ~h_sync_active;
    assign vsync = (V_POL != 0) ? v_sync_active  : ~v_sync_active;

    assign de = (h_cnt < H_ACTIVE) && (v_cnt < V_ACTIVE);
    assign x  = de ? h_cnt : 12'd0;
    assign y  = de ? v_cnt : 12'd0;

endmodule
