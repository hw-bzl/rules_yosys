// Divides the clock of the oscillator of the device.
module blinky (
    output reg led
);
    wire clk;

    OSC #(
        .DIV(4)
    ) osc (
        .clk(clk)
    );

    initial led = 1'b0;
    always @(posedge clk) led <= ~led;
endmodule
