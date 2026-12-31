// Registers around one rotator, so that every core path is register to register.
// DESIGN: 0 uncorrected, 1 corrected, 2 conventional, 3 corrected + merged,
// 4 uncorrected + merged. Area is read for the instance "dut" only.
module char_wrap #(parameter DESIGN = 0) (
    input  wire               clk,
    input  wire signed [15:0] x, y, theta,
    output reg  signed [15:0] xo, yo
);
    reg  signed [15:0] xi, yi, ti;
    wire signed [15:0] xd, yd;
    generate
        if (DESIGN == 2) begin : g
            conv_cordic dut (.clk(clk), .x(xi), .y(yi), .theta(ti), .xo(xd), .yo(yd));
        end else begin : g
            ud_cordic #(.CORRECT(DESIGN % 2), .MERGED(DESIGN >= 3)) dut
                (.clk(clk), .x(xi), .y(yi), .theta(ti), .xo(xd), .yo(yd));
        end
    endgenerate
    always @(posedge clk) begin
        xi <= x; yi <= y; ti <= theta;
        xo <= xd; yo <= yd;
    end
endmodule
