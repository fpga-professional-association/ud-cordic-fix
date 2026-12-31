// One constant-gain UD CORDIC micro-rotation, one register stage.
// Coefficients: 64+j35, 63+j16, 127+j16, then 2^i+j for i = 4..7.
// dir = 1 rotates by +a. dir = 0 rotates by -a by swapping x and y at both
// the input and the output, so the gain does not depend on the direction.
// Results are rounded half up, i.e. floor(v / 2^SH + 1/2).
module ud_stage #(parameter integer I = 1) (
    input  wire               clk, dir,
    input  wire signed [19:0] x, y,
    output reg  signed [19:0] xo, yo
);
    wire signed [19:0] a = dir ? x : y;
    wire signed [19:0] b = dir ? y : x;
    wire signed [19:0] p, q;       // p = (C a - S b) / 2^SH,  q = (S a + C b) / 2^SH

    generate
        if (I <= 3) begin : g_big
            wire signed [28:0] aw = a;
            wire signed [28:0] bw = b;
            wire signed [28:0] ps, qs;
            if (I == 1) begin : g1
                assign ps = (aw <<< 6) - (bw <<< 5) - (bw <<< 1) - bw + 29'sd32;
                assign qs = (bw <<< 6) + (aw <<< 5) + (aw <<< 1) + aw + 29'sd32;
                assign p = ps[25:6];
                assign q = qs[25:6];
            end else if (I == 2) begin : g2
                assign ps = (aw <<< 6) - aw - (bw <<< 4) + 29'sd32;
                assign qs = (bw <<< 6) - bw + (aw <<< 4) + 29'sd32;
                assign p = ps[25:6];
                assign q = qs[25:6];
            end else begin : g3
                assign ps = (aw <<< 7) - aw - (bw <<< 4) + 29'sd64;
                assign qs = (bw <<< 7) - bw + (aw <<< 4) + 29'sd64;
                assign p = ps[26:7];
                assign q = qs[26:7];
            end
        end else begin : g_small
            // Rounding folds into the carry-in, leaving one 20-bit addition.
            // floor(a - b/2^I + 1/2) = a - (b >>> I) - (frac(b/2^I) > 1/2)
            // floor(b + a/2^I + 1/2) = b + (a >>> I) + a[I-1]
            wire signed [19:0] bs = b >>> I;
            wire signed [19:0] as = a >>> I;
            wire gt = b[I-1] & (|b[I-2:0]);
            wire [20:0] sp = {a, 1'b1} + {~bs, ~gt};
            wire [20:0] sq = {b, 1'b1} + {as, a[I-1]};
            assign p = sp[20:1];
            assign q = sq[20:1];
        end
    endgenerate

    always @(posedge clk) begin
        xo <= dir ? p : q;
        yo <= dir ? q : p;
    end
endmodule
