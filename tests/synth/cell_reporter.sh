#!/usr/bin/env bash
# A reporter for `yosys_netlist`: the pass the log says was run, and how many
# cells the JSON netlist has.

set -euo pipefail

{
    echo "top: ${YOSYS_TOP}"
    echo "pass: $(grep -o -m 1 'Executing SYNTH_[A-Z0-9]* pass' "${YOSYS_LOG}")"
    echo "cells: $(grep -c '"type": "SB_' "${YOSYS_JSON}")"
} >"${YOSYS_REPORT}"
