`timescale 1ns / 1ps

module playfield #(
    parameter WIDTH       = 24,         
    parameter HEIGHT_VIS  = 48,         
    parameter HIDDEN_ROWS = 4,         
    parameter TICK_DIV    = 50000000    
)(
    input clk,
    input reset,
    input [1:0] ctrl,     
    input [15:0] rnd,     

    input [$clog2(WIDTH)-1:0] vga_col,
    input [$clog2(HEIGHT_VIS)-1:0] vga_row,
    output reg [3:0] vga_color,

    output reg [1:0] sound_ctrl,

    output reg gen_req,
    input [2:0] gen_piece_type,
    input [3:0] gen_piece_color,
    input [1:0] gen_shape_row [0:3],
    input [1:0] gen_shape_col [0:3],

    output reg game_over
);

    localparam TOTAL_H = HEIGHT_VIS + HIDDEN_ROWS;

    localparam C_EMPTY = 0;
    localparam C_WALL  = 8;

    localparam SND_SILENCE = 2'b00;
    localparam SND_LAND    = 2'b01;
    localparam SND_MOVE    = 2'b10;
    localparam SND_FALL    = 2'b11;

    // Ўирина строки в пам€ти доведена до степени двойки, чтобы формировать адрес конкатенацией.
    localparam ROW_BITS = $clog2(TOTAL_H);
    localparam COL_BITS = $clog2(WIDTH);
    (* ram_style = "distributed" *) reg [3:0] field [0:(TOTAL_H << COL_BITS)-1];
    function [ROW_BITS+COL_BITS-1:0] address(input integer row, input integer col);
        address = {row[ROW_BITS-1:0], col[COL_BITS-1:0]};
    endfunction
    reg [ROW_BITS-1:0] clear_row;
    reg [COL_BITS-1:0] clear_col;
    reg [1:0] lock_index;

    reg [2:0] cur_type;
    reg [3:0] cur_color;
    reg [1:0] cur_shape_row [0:3];
    reg [1:0] cur_shape_col [0:3];
    reg signed [31:0] cur_row, cur_col;
    reg piece_active;

    localparam COL_RANGE = WIDTH - 5;
    reg signed [31:0] rand_col;

    localparam ST_RESET      = 0;
    localparam ST_SPAWN_REQ  = 1;
    localparam ST_SPAWN_WAIT = 2;
    localparam ST_FALL       = 3;
    localparam ST_LOCK       = 4;
    localparam ST_GAMEOVER   = 5;
    reg [2:0] state;

    localparam ST_GEN_READY = 6;

    reg [31:0] tick_cnt;
    wire [31:0] tick_limit = (ctrl == 2'b11) ? (TICK_DIV >> 1) : TICK_DIV;
    wire tick_pulse = (tick_cnt == 0);

    reg [1:0] ctrl_prev;
    wire move_left  = (ctrl == 2'b01) && (ctrl_prev != 2'b01);
    wire move_right = (ctrl == 2'b10) && (ctrl_prev != 2'b10);

    wire clearing = (state == ST_RESET);
    wire write_cell = !reset && (clearing || state == ST_LOCK);
`ifdef TETRIS_ILA
    (* MARK_DEBUG = "TRUE" *) wire [ROW_BITS-1:0] ila_piece_row = cur_row[ROW_BITS-1:0];
    (* MARK_DEBUG = "TRUE" *) wire [COL_BITS-1:0] ila_piece_col = cur_col[COL_BITS-1:0];
    (* MARK_DEBUG = "TRUE" *) wire ila_piece_active = piece_active;
    (* MARK_DEBUG = "TRUE" *) wire ila_field_write = write_cell;
`endif
    wire [ROW_BITS+COL_BITS-1:0] write_addr = clearing ? address(clear_row, clear_col) :
        address(cur_row + cur_shape_row[lock_index], cur_col + cur_shape_col[lock_index]);
    wire [3:0] write_color = clearing ?
        ((clear_col == 0 || clear_col == WIDTH-1) ? C_WALL : C_EMPTY) : cur_color;

    // ѕровер€ем только запрошенную позицию.  аждый из четырЄх блоков читает
    // однобитную пам€ть зан€тости, котора€ обновл€етс€ вместе с пам€тью цветов.
    wire spawning = (state == ST_GEN_READY);
    wire signed [31:0] next_row = spawning ? 0 :
        ((move_left || move_right) ? cur_row : cur_row + 1);
    wire signed [31:0] next_col = spawning ? rand_col :
        (move_left ? cur_col - 1 : (move_right ? cur_col + 1 : cur_col));
    wire [3:0] blocked;
    genvar block_id;
    for (block_id = 0; block_id < 4; block_id = block_id+1) begin : collision_read
        wire [1:0] dy = spawning ? gen_shape_row[block_id] : cur_shape_row[block_id];
        wire [1:0] dx = spawning ? gen_shape_col[block_id] : cur_shape_col[block_id];
        wire signed [31:0] br = next_row + dy;
        wire signed [31:0] bc = next_col + dx;
        (* ram_style = "distributed" *) reg occupied [0:(TOTAL_H << COL_BITS)-1];
        always @(posedge clk)
            if (write_cell) occupied[write_addr] <= (write_color != C_EMPTY);
        assign blocked[block_id] = br < 0 || br >= TOTAL_H || bc < 0 || bc >= WIDTH ||
                                   occupied[address(br, bc)];
    end
    wire collision = |blocked;

    always @(posedge clk) begin
        if (reset) begin
            state        <= ST_RESET;
            gen_req      <= 0;
            sound_ctrl   <= SND_SILENCE;
            game_over    <= 0;
            piece_active <= 0;
            tick_cnt     <= 0;
            ctrl_prev    <= 2'b00;
            rand_col     <= 1;

            clear_row <= 0;
            clear_col <= 0;
            lock_index <= 0;
        end else begin
            ctrl_prev  <= ctrl;
            sound_ctrl <= SND_SILENCE; 
            gen_req    <= 0;

            case (state)

                ST_RESET: begin
                    if (clear_col == WIDTH-1) begin
                        clear_col <= 0;
                        if (clear_row == TOTAL_H-1) state <= ST_SPAWN_REQ;
                        else clear_row <= clear_row + 1'b1;
                    end else clear_col <= clear_col + 1'b1;
                end

                ST_SPAWN_REQ: begin
                    gen_req  <= 1;
                    rand_col <= 1 + (rnd % COL_RANGE);
                    state    <= ST_SPAWN_WAIT;
                end

                // ћодуль shape_gen регистрирует выходы на фронте такта с запросом.
                ST_SPAWN_WAIT: state <= ST_GEN_READY;
                ST_GEN_READY: begin
                    cur_type       <= gen_piece_type;
                    cur_color      <= gen_piece_color;
                    cur_shape_row  <= gen_shape_row;
                    cur_shape_col  <= gen_shape_col;
                    cur_row        <= 0;
                    cur_col        <= rand_col;

                    if (collision) begin
                        piece_active <= 0;
                        game_over    <= 1;
                        state        <= ST_GAMEOVER;
                    end else begin
                        piece_active <= 1;
                        tick_cnt     <= 0;
                        state        <= ST_FALL;
                    end
                end

                ST_FALL: begin
                    if (move_left && !collision) begin
                        cur_col    <= cur_col - 1;
                        sound_ctrl <= SND_MOVE;
                    end else if (move_right && !collision) begin
                        cur_col    <= cur_col + 1;
                        sound_ctrl <= SND_MOVE;
                    end

                    // –азносим ход по кнопке и падение по разным тактам, чтобы провер€ть фактическую позицию.
                    if (move_left || move_right) begin
                        tick_cnt <= tick_cnt;
                    end else if (tick_pulse) begin
                        tick_cnt <= tick_limit - 1;
                        if (!collision) begin
                            cur_row    <= cur_row + 1;
                            // ѕервый шаг новой фигуры не должен прерывать звук приземлени€.
                            if (cur_row != 0) sound_ctrl <= SND_FALL;
                        end else begin
                            sound_ctrl <= SND_LAND;
                            state <= ST_LOCK;
                        end
                    end else begin
                        tick_cnt <= tick_cnt - 1;
                    end
                end
                
                ST_LOCK: begin
                    if (lock_index == 3) begin
                        piece_active <= 0;
                        state <= ST_SPAWN_REQ;
                    end
                    lock_index <= lock_index + 1'b1;
                end

                ST_GAMEOVER: begin
                    state <= ST_GAMEOVER;
                end

                default: state <= ST_RESET;
            endcase
        end
    end


    // ќдна запись за такт позвол€ет синтезировать поле как распределЄнную пам€ть.
    always @(posedge clk) begin
        if (write_cell) field[write_addr] <= write_color;
    end

    integer k2;
    reg [3:0] base_color;
    reg overlay_hit;
    reg [3:0] overlay_color;
    wire signed [31:0] field_row = {1'b0, vga_row} + HIDDEN_ROWS;
    wire signed [31:0] field_col = {1'b0, vga_col};

    always @(*) begin
        base_color    = field[address(field_row,field_col)];
        overlay_hit   = 0;
        overlay_color = C_EMPTY;
        if (piece_active) begin
            for (k2 = 0; k2 < 4; k2 = k2 + 1) begin
                if ((cur_row + cur_shape_row[k2] == field_row) &&
                    (cur_col + cur_shape_col[k2] == field_col)) begin
                    overlay_hit   = 1;
                    overlay_color = cur_color;
                end
            end
        end
        vga_color = overlay_hit ? overlay_color : base_color;
    end

endmodule

