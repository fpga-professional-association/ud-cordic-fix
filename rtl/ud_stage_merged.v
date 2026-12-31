// Same function as ud_stage, bit for bit, without the swap multiplexers.
// Expanding the double swap gives
//   dir = 1: X = C x - S y, Y = C y + S x      dir = 0: X = C x + S y, Y = C y - S x
// so the direction becomes the add/subtract control of the last adder, which
// shares a look-up table with the adder on Agilex. This is our variant; the paper
// (after Garrido's UD CORDIC) uses the swaps.
module ud_stage_merged #(parameter integer I = 1) (
    input  wire               clk, dir,
    input  wire signed [19:0] x, y,
    output reg  signed [19:0] xo, yo
);
    generate
        if (I <= 3) begin : g_big
            localparam integer SH = (I == 3) ? 7 : 6;
            wire signed [28:0] xw = x;
            wire signed [28:0] yw = y;
            wire signed [28:0] half = 29'sd1 <<< (SH - 1);
            wire signed [28:0] cx, cy, sx, sy;      // C x + half, C y + half, S x, S y
            if (I == 1) begin : g1
                assign cx = (xw <<< 6) | half;
                assign cy = (yw <<< 6) | half;
                assign sx = (xw <<< 5) + (xw <<< 1) + xw;
                assign sy = (yw <<< 5) + (yw <<< 1) + yw;
            end else begin : g23
                assign cx = ((xw <<< SH) | half) - xw;
                assign cy = ((yw <<< SH) | half) - yw;
                assign sx = xw <<< 4;
                assign sy = yw <<< 4;
            end
            wire [29:0] px = {cx, 1'b1} + {sy ^ {29{dir}},  dir};
            wire [29:0] py = {cy, 1'b1} + {sx ^ {29{~dir}}, ~dir};
            always @(posedge clk) begin
                xo <= px[SH+20:SH+1];
                yo <= py[SH+20:SH+1];
            end
        end else begin : g_small
            wire signed [19:0] xs = x >>> I;
            wire signed [19:0] ys = y >>> I;
            // Carry-in for round half up: bit I-1 when adding; when subtracting,
            // take one more away only if the dropped fraction exceeds one half.
            wire gx = x[I-1] & (|x[I-2:0]);
            wire gy = y[I-1] & (|y[I-2:0]);
            wire [20:0] px = {x, 1'b1} + {ys ^ {20{dir}},  dir ? ~gy : y[I-1]};
            wire [20:0] py = {y, 1'b1} + {xs ^ {20{~dir}}, dir ? x[I-1] : ~gx};
            always @(posedge clk) begin
                xo <= px[20:1];
                yo <= py[20:1];
            end
        end
    endgenerate
endmodule
