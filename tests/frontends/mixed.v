module mixed (
    input  wire a,
    output wire b
);
    leaf u_leaf (
        .a(a),
        .b(b)
    );
endmodule
