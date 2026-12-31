// Self-checking: compares every output of all three rotators with the Python
// model (tb/expected.hex), then checks the signatures the board will report.
// +restart first runs a shortened pass, then a full one from the restart.
// +corrupt overrides one output once, to show that the checks can fail.
`timescale 1ns/1ps
module tb_selftest #(parameter VARIANTS = 0);
    localparam N = 411776;
    reg clk = 0, rst = 1, start = 0;
    always #3 clk = ~clk;
    wire done;
    wire [2:0] pass;
    wire [31:0] s0, s1, s2;
    selftest dut (.clk(clk), .rst(rst), .start(start), .done(done), .pass(pass),
                  .sig_ud(s0), .sig_fix(s1), .sig_conv(s2));

    // The merged-stage variants are not in the board design; checked when VARIANTS = 1.
    wire signed [15:0] xum, yum, xfm, yfm;
    generate if (VARIANTS) begin : g_var
        ud_cordic #(.CORRECT(0), .MERGED(1)) m0 (.clk(clk), .x(dut.x), .y(dut.y),
            .theta(dut.th), .xo(xum), .yo(yum));
        ud_cordic #(.CORRECT(1), .MERGED(1)) m1 (.clk(clk), .x(dut.x), .y(dut.y),
            .theta(dut.th), .xo(xfm), .yo(yfm));
    end endgenerate

    reg [95:0] exp [0:N-1];
    reg corrupt = 0;
    integer nu = 0, nc = 0, bad = 0;
    always @(negedge clk) begin
        if (dut.vp[9]) begin
            if ({dut.xu, dut.yu} !== exp[nu][95:64]) bad = bad + 1;
            if ({dut.xf, dut.yf} !== exp[nu][63:32]) bad = bad + 1;
            if (VARIANTS && {xum, yum} !== exp[nu][95:64]) bad = bad + 1;
            if (VARIANTS && {xfm, yfm} !== exp[nu][63:32]) bad = bad + 1;
            nu = nu + 1;
        end
        if (dut.vp[13]) begin
            if ({dut.xc, dut.yc} !== exp[nc][31:0]) bad = bad + 1;
            nc = nc + 1;
        end
        if (corrupt && nu == 1000) force dut.u_fix.xo = 16'h7FFF;  // out of range
        if (corrupt && nu == 1001) release dut.u_fix.xo;
    end

    initial begin
        corrupt = $test$plusargs("corrupt");
        $readmemh("tb/expected.hex", exp);
        repeat (5) @(posedge clk);
        rst <= 0;
        if ($test$plusargs("restart")) begin
            // Jump close to the end so the first pass finishes early. Its
            // signatures must be wrong; the restarted pass must be right.
            @(posedge clk) start <= 1;
            repeat (40) @(posedge clk);
            force dut.t = 16'sd25730;
            @(posedge clk);
            release dut.t;
            start <= 0;
            wait (done);
            @(negedge clk);
            $display("short pass: pass %b", pass);
            if (pass != 3'b000) begin $display("FAIL"); $finish_and_return(1); end
            repeat (20) @(posedge clk);
        end
        @(negedge clk);
        nu = 0; nc = 0; bad = 0;
        @(posedge clk) start <= 1;
        repeat (30) @(posedge clk);
        start <= 0;
        wait (!done);
        wait (done);
        @(negedge clk);
        $display("outputs %0d/%0d mismatches %0d pass %b sig %h %h %h",
                 nu, nc, bad, pass, s0, s1, s2);
        if (nu != N || nc != N || bad != 0 || pass != 3'b111) begin
            $display("FAIL"); $finish_and_return(1);
        end
        $display("PASS");
        $finish;
    end
endmodule
