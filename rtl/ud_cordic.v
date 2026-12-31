// 16-bit binary uniformly distributed (UD) CORDIC rotator, latency 10.
//   CORRECT = 0 : directions and nano-rotation straight from the angle bits
//   CORRECT = 1 : adds the mismatch-absorbing nano-rotation (arXiv 2612.45688):
//                 a 16-word table of accumulated angle error and one subtraction
//   MERGED = 1  : our variant of the stages, same outputs (see ud_stage_merged)
// x, y, xo, yo: Q2.14, |x + jy| <= 1.  theta: Q3.13 radians in [-pi, pi).
// Output carries the constant gain 1.160615.
module ud_cordic #(parameter CORRECT = 1, parameter MERGED = 0) (
    input  wire               clk,
    input  wire signed [15:0] x, y, theta,
    output reg  signed [15:0] xo, yo
);
    wire signed [19:0] xs [0:7];
    wire signed [19:0] ys [0:7];
    wire signed [13:0] th;

    trivial_rot u_quad (.clk(clk), .x(x), .y(y), .theta(theta),
                        .xo(xs[0]), .yo(ys[0]), .th(th));

    // u = (theta + 1) / 2: invert the sign bit. The top 7 bits are the directions.
    wire [13:0] u = {~th[13], th[12:0]};
    wire [6:0]  c = u[13:7];
    wire [6:0]  l = u[6:0];          // r = (l - 64) / 2^13

    // Nano-rotation index k = round(1024 (r - chat))
    wire signed [4:0] k;
    generate
        if (CORRECT) begin : g_fix
            // chat in units of 2^-16 rad, for directions c1..c4. Values come from
            // model/cordic_model.py, which also checks them against this file.
            reg signed [8:0] chat;
            always @* case (c[6:3])
                4'b0000: chat =  9'sd40;    4'b0001: chat =  9'sd29;
                4'b0010: chat =  9'sd82;    4'b0011: chat =  9'sd72;
                4'b0100: chat = -9'sd129;   4'b0101: chat = -9'sd140;
                4'b0110: chat = -9'sd87;    4'b0111: chat = -9'sd98;
                4'b1000: chat =  9'sd98;    4'b1001: chat =  9'sd87;
                4'b1010: chat =  9'sd140;   4'b1011: chat =  9'sd129;
                4'b1100: chat = -9'sd72;    4'b1101: chat = -9'sd82;
                4'b1110: chat = -9'sd29;    default: chat = -9'sd40;
            endcase
            // 8 (l - 64) + 32 - chat; the constant is absorbed as 8 (l - 60)
            wire signed [7:0]  lm = {1'b0, l} - 8'sd60;
            wire signed [11:0] s  = $signed({lm, 3'b000}) - chat;
            assign k = s[10:6];
        end else begin : g_raw
            wire signed [7:0] s = {1'b0, l} - 8'sd60;
            assign k = s[7:3];
        end
    endgenerate

    // |k| = m1 + m2 with m1 in {0,4,8} and m2 in {-1,0,1,2}: at most two signed
    // powers of two for every |k| <= 10.
    wire       kneg = k[4];
    wire [3:0] kabs = kneg ? -k[3:0] : k[3:0];
    reg  [3:0] kc;                    // {m1 is 8, m1 is 4, m2}
    always @* case (kabs)
        4'd0:  kc = 4'b00_00;  4'd1:  kc = 4'b00_01;  4'd2:  kc = 4'b00_10;
        4'd3:  kc = 4'b01_11;  4'd4:  kc = 4'b01_00;  4'd5:  kc = 4'b01_01;
        4'd6:  kc = 4'b01_10;  4'd7:  kc = 4'b10_11;  4'd8:  kc = 4'b10_00;
        4'd9:  kc = 4'b10_01;  4'd10: kc = 4'b10_10;  default: kc = 4'bxx_xx;
    endcase

    // Control pipeline. k is found alongside micro-rotation 1, then waits.
    reg [4:0] kp [1:7];
    reg [6:0] cp [1:6];
    integer n;
    always @(posedge clk) begin
        kp[1] <= {kneg, kc};
        cp[1] <= c;
        for (n = 2; n <= 7; n = n + 1) kp[n] <= kp[n-1];
        for (n = 2; n <= 6; n = n + 1) cp[n] <= cp[n-1];
    end

    wire [6:0] dir = {cp[6][0], cp[5][1], cp[4][2], cp[3][3], cp[2][4], cp[1][5], c[6]};
    genvar i;
    generate for (i = 1; i <= 7; i = i + 1) begin : g_st
        if (MERGED) begin : g_m
            ud_stage_merged #(.I(i)) u_s (.clk(clk), .dir(dir[i-1]),
                .x(xs[i-1]), .y(ys[i-1]), .xo(xs[i]), .yo(ys[i]));
        end else begin : g_s
            ud_stage #(.I(i)) u_s (.clk(clk), .dir(dir[i-1]),
                .x(xs[i-1]), .y(ys[i-1]), .xo(xs[i]), .yo(ys[i]));
        end
    end endgenerate

    // Nano-rotation by 1024 + jk
    function signed [23:0] mulk(input signed [19:0] v, input [3:0] kk);
        reg signed [23:0] ve, t1, t2;
        begin
            ve = v;
            t1 = kk[3] ? (ve <<< 3) : kk[2] ? (ve <<< 2) : 24'sd0;
            case (kk[1:0])
                2'b00: t2 = 24'sd0;
                2'b01: t2 = ve;
                2'b10: t2 = ve <<< 1;
                default: t2 = ~ve;     // -v - 1; the +1 is added below
            endcase
            mulk = t1 + t2 + (kk[1:0] == 2'b11);
        end
    endfunction

    wire signed [23:0] kx = mulk(xs[7], kp[7][3:0]);
    wire signed [23:0] ky = mulk(ys[7], kp[7][3:0]);
    wire signed [30:0] xw = {xs[7], 10'd512};
    wire signed [30:0] yw = {ys[7], 10'd512};
    wire signed [30:0] xn = kp[7][4] ? xw + ky : xw - ky;
    wire signed [30:0] yn = kp[7][4] ? yw - kx : yw + kx;
    reg  signed [19:0] xr, yr;
    wire signed [19:0] xq = xr + 20'sd8;
    wire signed [19:0] yq = yr + 20'sd8;
    always @(posedge clk) begin
        xr <= xn[29:10];  yr <= yn[29:10];
        xo <= xq[19:4];   yo <= yq[19:4];
    end
endmodule
