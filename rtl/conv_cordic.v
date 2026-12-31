// Conventional 16-bit CORDIC rotator with 12 micro-rotations, latency 14.
// Same interface and quadrant stage as ud_cordic. The remaining angle is tracked
// with 17 fractional bits (the paper does not give this width). Gain 1.646760.
module conv_cordic (
    input  wire               clk,
    input  wire signed [15:0] x, y, theta,
    output reg  signed [15:0] xo, yo
);
    wire signed [19:0] xs [0:12];
    wire signed [19:0] ys [0:12];
    wire signed [17:0] zs [0:12];
    wire signed [13:0] th;

    trivial_rot u_quad (.clk(clk), .x(x), .y(y), .theta(theta),
                        .xo(xs[0]), .yo(ys[0]), .th(th));
    assign zs[0] = {th, 4'b0000};

    // round(atan(2^-i) * 2^17)
    function signed [17:0] ang(input integer i);
        case (i)
            0: ang = 18'sd102944;  1: ang = 18'sd60771;  2: ang = 18'sd32110;
            3: ang = 18'sd16299;   4: ang = 18'sd8181;   5: ang = 18'sd4095;
            6: ang = 18'sd2048;    7: ang = 18'sd1024;   8: ang = 18'sd512;
            9: ang = 18'sd256;    10: ang = 18'sd128;    default: ang = 18'sd64;
        endcase
    endfunction

    genvar i;
    generate for (i = 0; i < 12; i = i + 1) begin : g_st
        reg signed [19:0] xr, yr;
        reg signed [17:0] zr;
        wire neg = zs[i][17];
        wire signed [19:0] xsh = xs[i] >>> i;
        wire signed [19:0] ysh = ys[i] >>> i;
        wire cx, cy;                       // rounding bits, used as carry-in
        if (i == 0) begin : g_c0
            assign cx = 1'b0;
            assign cy = 1'b0;
        end else begin : g_c
            assign cx = xs[i][i-1];
            assign cy = ys[i][i-1];
        end
        // neg = 0: x - y', y + x', z - a.  neg = 1: x + y', y - x', z + a.
        wire [20:0] sx = {xs[i], 1'b1} + {ysh ^ {20{~neg}}, cy ^ ~neg};
        wire [20:0] sy = {ys[i], 1'b1} + {xsh ^ {20{neg}},  cx ^ neg};
        always @(posedge clk) begin
            xr <= sx[20:1];
            yr <= sy[20:1];
            zr <= neg ? zs[i] + ang(i) : zs[i] - ang(i);
        end
        assign xs[i+1] = xr;
        assign ys[i+1] = yr;
        assign zs[i+1] = zr;
    end endgenerate

    wire signed [19:0] xq = xs[12] + 20'sd8;
    wire signed [19:0] yq = ys[12] + 20'sd8;
    always @(posedge clk) begin
        xo <= xq[19:4];
        yo <= yq[19:4];
    end
endmodule
