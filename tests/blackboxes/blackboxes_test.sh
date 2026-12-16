#!/usr/bin/env bash
# Checks that the cells of `blackboxes` are still in what Yosys writes.
#
# Args:
#   $1: the flattened design of `blinky.v`, as JSON.
#   $2: its `synth_ice40` netlist, as JSON.

set -euo pipefail

DESIGN="${1:?design required}"
NETLIST="${2:?netlist required}"

fail() {
    echo "ERROR: $1" >&2
    exit 1
}

for out in "${DESIGN}" "${NETLIST}"; do
    # Read in full, the oscillator would be flattened into the design and
    # its delay rejected.
    grep -q '"type": "OSC"' "${out}" || fail "${out} lost the oscillator"
    grep -q '"blackbox": "0*1"' "${out}" || fail "${out} has no blackbox module"

    # The parameter of the instance is kept for whatever places it.
    grep -q '"DIV": "0*100"' "${out}" || fail "${out} lost the parameter of the oscillator"
done
