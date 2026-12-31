// Quadrant (trivial) rotation, one register stage.
// theta is Q3.13 radians in [-25736, 25735]. Leaves th in [-6434, 6434] (Q1.13)
// and widens x, y from Q2.14 to the 20-bit Q2.18 internal format.
module trivial_rot (
    input  wire               clk,
    input  wire signed [15:0] x, y, theta,
    output reg  signed [19:0] xo, yo,
    output reg  signed [13:0] th
);
    localparam signed [15:0] HALF_PI = 16'sd12868;   // round(pi/2 * 2^13)
    wire signed [19:0] xe = {x, 4'b0};
    wire signed [19:0] ye = {y, 4'b0};
    wire ge3 = theta >= 16'sd19302;
    wire ge1 = theta >= 16'sd6434;
    wire gm1 = theta > -16'sd6434;
    wire gm3 = theta > -16'sd19302;

    always @(posedge clk) begin
        if (ge3 || !gm3) begin                       // +-180 degrees
            xo <= -xe; yo <= -ye;
            th <= ge3 ? theta - 2*HALF_PI : theta + 2*HALF_PI;
        end else if (ge1) begin                      // +90
            xo <= -ye; yo <= xe;  th <= theta - HALF_PI;
        end else if (!gm1) begin                     // -90
            xo <= ye;  yo <= -xe; th <= theta + HALF_PI;
        end else begin
            xo <= xe;  yo <= ye;  th <= theta[13:0];
        end
    end
endmodule
