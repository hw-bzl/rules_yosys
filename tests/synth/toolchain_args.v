// Only parses when the toolchain passes `-D FROM_TOOLCHAIN_ARGS`.
module toolchain_args (
    input  wire a,
    output wire b
);
`ifdef FROM_TOOLCHAIN_ARGS
    assign b = ~a;
`else
    this is not Verilog
`endif
endmodule
