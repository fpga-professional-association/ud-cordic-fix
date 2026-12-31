// Runs all 51,472 angles x 8 vectors (411,776 rotations) through the three
// rotators and compares a 32-bit signature of each output stream with the value
// computed by model/cordic_model.py. Vector magnitudes lie in [0.5, 0.902).
module selftest (
    input  wire        clk, rst, start,
    output reg         done,
    output reg  [2:0]  pass,              // {conventional, corrected, uncorrected}
    output wire [31:0] sig_ud, sig_fix, sig_conv
);
    `include "golden.vh"
    localparam signed [15:0] T_FIRST = -16'sd25736;
    localparam signed [15:0] T_LAST  =  16'sd25735;

    reg         run;
    reg  [2:0]  vec;
    reg signed [15:0] t;
    reg  [31:0] rng;
    reg         start_q, start_qq;

    // xorshift32
    function [31:0] step(input [31:0] s);
        reg [31:0] a, b;
        begin
            a = s ^ (s << 13);
            b = a ^ (a >> 17);
            step = b ^ (b << 5);
        end
    endfunction

    wire go   = start_q & ~start_qq;
    wire last = (t == T_LAST) && (vec == 3'd7);
    always @(posedge clk) begin
        start_q  <= start;
        start_qq <= start_q;
        if (rst) begin
            run <= 1'b0; vec <= 3'd0; t <= T_FIRST; rng <= 32'h2612_4568;
        end else if (go) begin
            run <= 1'b1; vec <= 3'd0; t <= T_FIRST; rng <= 32'h2612_4568;
        end else if (run) begin
            rng <= step(rng);
            vec <= vec + 3'd1;
            if (vec == 3'd7) t <= t + 16'sd1;
            if (last) run <= 1'b0;
        end
    end

    // One component has magnitude 0.5 to 0.75, the other -0.5 to 0.5.
    wire [13:0] majm = {2'b10, rng[11:0]};
    wire signed [15:0] maj = rng[26] ? -$signed({2'b00, majm}) : $signed({2'b00, majm});
    wire signed [15:0] min = {{2{rng[25]}}, rng[25:12]};
    reg  signed [15:0] x, y, th;
    reg  v0;
    always @(posedge clk) begin
        x  <= rng[27] ? min : maj;
        y  <= rng[27] ? maj : min;
        th <= t;
        v0 <= run & ~rst & ~go;
    end

    wire signed [15:0] xu, yu, xf, yf, xc, yc;
    ud_cordic #(.CORRECT(0)) u_ud   (.clk(clk), .x(x), .y(y), .theta(th), .xo(xu), .yo(yu));
    ud_cordic #(.CORRECT(1)) u_fix  (.clk(clk), .x(x), .y(y), .theta(th), .xo(xf), .yo(yf));
    conv_cordic              u_conv (.clk(clk), .x(x), .y(y), .theta(th), .xo(xc), .yo(yc));

    reg [14:0] vp;                        // vp[n] is v0 delayed n+1 cycles
    always @(posedge clk) vp <= (rst | go) ? 15'd0 : {vp[13:0], v0};

    signature u_sg0 (.clk(clk), .clr(rst | go), .en(vp[9]),  .d({xu, yu}), .sig(sig_ud));
    signature u_sg1 (.clk(clk), .clr(rst | go), .en(vp[9]),  .d({xf, yf}), .sig(sig_fix));
    signature u_sg2 (.clk(clk), .clr(rst | go), .en(vp[13]), .d({xc, yc}), .sig(sig_conv));

    always @(posedge clk) begin
        if (rst | go) begin
            done <= 1'b0; pass <= 3'b000;
        end else if (vp[14] & ~vp[13]) begin
            done <= 1'b1;
            pass <= {sig_conv == GOLD_CONV, sig_fix == GOLD_FIX, sig_ud == GOLD_UD};
        end
    end
endmodule

// 32-bit multiple-input signature register, x^32 + x^22 + x^2 + x + 1
module signature (
    input  wire        clk, clr, en,
    input  wire [31:0] d,
    output reg  [31:0] sig
);
    always @(posedge clk)
        if (clr)     sig <= 32'hFFFF_FFFF;
        else if (en) sig <= ({sig[30:0], 1'b0} ^ (sig[31] ? 32'h0040_0007 : 32'h0)) ^ d;
endmodule
