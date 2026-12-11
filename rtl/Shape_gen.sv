`timescale 1ns / 1ps

module shape_gen (
    input clk,
    input reset,
    input next_piece_req,
    input [15:0] rnd,

    output reg [2:0] piece_type,
    output reg [3:0] piece_color,
    output reg [1:0] shape_row [0:3],
    output reg [1:0] shape_col [0:3]
);

    localparam T_I = 0;
    localparam T_O = 1;
    localparam T_T = 2;
    localparam T_S = 3;
    localparam T_Z = 4;
    localparam T_J = 5;
    localparam T_L = 6;

    
    localparam C_EMPTY = 0;
    localparam C_I = 1;
    localparam C_O = 2;
    localparam C_T = 3;
    localparam C_S = 4;
    localparam C_Z = 5;
    localparam C_J = 6;
    localparam C_L = 7;

    wire [2:0] rnd_type = rnd[9:0] % 7;
    wire [1:0] rot_k    = rnd[12:11];

    // форма до поворота
    reg [1:0] base_row [0:3];
    reg [1:0] base_col [0:3];
    integer k;

    always @(posedge clk) begin
        if (reset) begin
            piece_type  <= T_I;
            piece_color <= C_I;
            shape_row[0] <= 2'd0; shape_col[0] <= 2'd0;
            shape_row[1] <= 2'd0; shape_col[1] <= 2'd1;
            shape_row[2] <= 2'd0; shape_col[2] <= 2'd2;
            shape_row[3] <= 2'd0; shape_col[3] <= 2'd3;
        end else if (next_piece_req) begin
            piece_type <= rnd_type;

            // форма без поворота
            case (rnd_type)
                T_I: begin
                    piece_color <= C_I;
                    base_row[0]=2'd0; base_col[0]=2'd0;
                    base_row[1]=2'd0; base_col[1]=2'd1;
                    base_row[2]=2'd0; base_col[2]=2'd2;
                    base_row[3]=2'd0; base_col[3]=2'd3;
                end
                T_O: begin
                    piece_color <= C_O;
                    base_row[0]=2'd0; base_col[0]=2'd1;
                    base_row[1]=2'd0; base_col[1]=2'd2;
                    base_row[2]=2'd1; base_col[2]=2'd1;
                    base_row[3]=2'd1; base_col[3]=2'd2;
                end
                T_T: begin
                    piece_color <= C_T;
                    base_row[0]=2'd0; base_col[0]=2'd1;
                    base_row[1]=2'd1; base_col[1]=2'd0;
                    base_row[2]=2'd1; base_col[2]=2'd1;
                    base_row[3]=2'd1; base_col[3]=2'd2;
                end
                T_S: begin
                    piece_color <= C_S;
                    base_row[0]=2'd0; base_col[0]=2'd1;
                    base_row[1]=2'd0; base_col[1]=2'd2;
                    base_row[2]=2'd1; base_col[2]=2'd0;
                    base_row[3]=2'd1; base_col[3]=2'd1;
                end
                T_Z: begin
                    piece_color <= C_Z;
                    base_row[0]=2'd0; base_col[0]=2'd0;
                    base_row[1]=2'd0; base_col[1]=2'd1;
                    base_row[2]=2'd1; base_col[2]=2'd1;
                    base_row[3]=2'd1; base_col[3]=2'd2;
                end
                T_J: begin
                    piece_color <= C_J;
                    base_row[0]=2'd0; base_col[0]=2'd0;
                    base_row[1]=2'd1; base_col[1]=2'd0;
                    base_row[2]=2'd1; base_col[2]=2'd1;
                    base_row[3]=2'd1; base_col[3]=2'd2;
                end
                T_L: begin
                    piece_color <= C_L;
                    base_row[0]=2'd0; base_col[0]=2'd2;
                    base_row[1]=2'd1; base_col[1]=2'd0;
                    base_row[2]=2'd1; base_col[2]=2'd1;
                    base_row[3]=2'd1; base_col[3]=2'd2;
                end
                default: begin
                    piece_color <= C_EMPTY;
                    base_row[0]=0; base_col[0]=0;
                    base_row[1]=0; base_col[1]=0;
                    base_row[2]=0; base_col[2]=0;
                    base_row[3]=0; base_col[3]=0;
                end
            endcase

            // поворот каждого блока rot_k*90
            for (k = 0; k < 4; k = k + 1) begin
                case (rot_k)
                    2'd0: begin
                        shape_row[k] <= base_row[k];


shape_col[k] <= base_col[k];
                    end
                    2'd1: begin
                        shape_row[k] <= base_col[k];
                        shape_col[k] <= 2'd3 - base_row[k];
                    end
                    2'd2: begin
                        shape_row[k] <= 2'd3 - base_row[k];
                        shape_col[k] <= 2'd3 - base_col[k];
                    end
                    2'd3: begin
                        shape_row[k] <= 2'd3 - base_col[k];
                        shape_col[k] <= base_row[k];
                    end
                endcase
            end
        end
    end

endmodule
