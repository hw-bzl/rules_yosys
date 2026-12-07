#!/usr/bin/env bash
# Checks what `cell_reporter.sh` wrote for a `synth_ice40` run.
#
# Args:
#   $1: the report.

set -euo pipefail

REPORT="${1:?report required}"

fail() {
    echo "ERROR: $1" >&2
    echo "--- ${REPORT}" >&2
    cat "${REPORT}" >&2
    exit 1
}

grep -q "^top: counter$" "${REPORT}" || fail "YOSYS_TOP did not reach the reporter"
grep -q "^pass: Executing SYNTH_ICE40 pass$" "${REPORT}" || fail "the reporter did not read the log"
grep -q "^cells: [1-9]" "${REPORT}" || fail "the reporter did not read the netlist"
