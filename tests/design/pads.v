// A pad that is released while `en` is low.
module pad_driver (
    input  wire en,
    input  wire d,
    inout  wire pad
);
    assign pad = en ? d : 1'bz;
endmodule

// The pad driver, and a register that reads the pad.
module pads (
    input  wire clk,
    input  wire en,
    input  wire d,
    inout  wire pad,
    output reg  q
);
    pad_driver driver (
        .en(en),
        .d(d),
        .pad(pad)
    );

    always @(posedge clk) q <= pad ^ d;
endmodule
