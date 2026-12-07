#!/usr/bin/env bash
# Checks the synthesized ROM for the define it was built with. The header, the
# package and the data file need no check: Yosys fails without them.
#
# Args:
#   $1: the Verilog netlist of `rom`.

set -euo pipefail

NETLIST="${1:?netlist required}"

fail() {
    echo "ERROR: $1" >&2
    echo "--- ${NETLIST}" >&2
    cat "${NETLIST}" >&2
    exit 1
}

grep -q "module rom" "${NETLIST}" || fail "no \`rom\` module"

# `WITH_OUTPUT_REG` registers the output.
grep -q "posedge clk" "${NETLIST}" || fail "the output is not registered"
