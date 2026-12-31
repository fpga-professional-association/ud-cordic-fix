// AXC3000 (Agilex 3 A3CY100BM16AE7S) self-test top.
// The test runs once after configuration, and again on each falling edge of the
// JTAG source bit. LED1: slow blink = all three signatures match,
// fast blink = at least one is wrong, dark = still running.
module axc3000_cordic_top (
    input  wire CLK_25M_C,
    output wire LED1
);
    wire ninit_done, clk, locked, src;
    rrip   u_rrip (.ninit_done(ninit_done));
    pll150 u_pll  (.refclk(CLK_25M_C), .rst(ninit_done), .outclk_0(clk), .locked(locked));

    // reset synchroniser: asserted asynchronously, released on clk
    reg [3:0] rs;
    always @(posedge clk or negedge locked)
        if (!locked) rs <= 4'hF;
        else         rs <= {rs[2:0], 1'b0};

    reg [25:0] cnt;
    reg        auto, rst;
    always @(posedge clk) begin
        rst <= rs[3];
        cnt <= rst ? 26'd0 : cnt + 26'd1;
        if (rst)          auto <= 1'b0;
        else if (cnt[10]) auto <= 1'b1;
    end

    reg [2:0] ss;
    always @(posedge clk) ss <= {ss[1:0], src};

    wire        done;
    wire [2:0]  pass;
    wire [31:0] s0, s1, s2;
    selftest u_test (.clk(clk), .rst(rst), .start(auto ^ ss[2]), .done(done), .pass(pass),
                     .sig_ud(s0), .sig_fix(s1), .sig_conv(s2));

    // probe = {locked, done, pass[2:0], sig_conv, sig_fix, sig_ud}
    issp u_issp (.source_clk(clk), .source(src), .probe({locked, done, pass, s2, s1, s0}));

    reg led;
    always @(posedge clk) led <= done & (&pass ? cnt[25] : cnt[22]);
    assign LED1 = led;
endmodule
