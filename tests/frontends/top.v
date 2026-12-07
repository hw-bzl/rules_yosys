`include "defs.vh"

module top (
    input  wire a,
    output wire b
);
    assign b = ~a;
endmodule
