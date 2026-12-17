// A register, so that synthesis has a cell of the device to map to.
module inverter (
    input  wire clk,
    input  wire a,
    output reg  b
);
    always @(posedge clk) b <= ~a;
endmodule
