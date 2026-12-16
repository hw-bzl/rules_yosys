// A primitive of a device, as its vendor ships it: with the model a
// simulator runs.
module OSC #(
    parameter DIV = 1
) (
    output reg clk
);
    initial clk = 1'b0;
    always #(DIV) clk = ~clk;
endmodule
