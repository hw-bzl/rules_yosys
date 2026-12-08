#!/usr/bin/env bash
# Checks what `yosys_design` writes for `pads.v`.
#
# Args:
#   $1: the flattened design, as JSON.
#   $2: the design with its hierarchy, as JSON.
#   $3: the `synth_ice40` netlist of the same sources, as JSON.

set -euo pipefail

FLAT="${1:?flattened design required}"
HIERARCHY="${2:?design with hierarchy required}"
NETLIST="${3:?netlist required}"

fail() {
    echo "ERROR: $1" >&2
    exit 1
}

# The design is elaborated and not synthesized: the register is a `$dff`
# where the netlist has a cell of the device.
grep -q '"type": "SB_' "${NETLIST}" || fail "the netlist has no cell of the device"
for design in "${FLAT}" "${HIERARCHY}"; do
    grep -q '"type": "\$dff"' "${design}" || fail "${design} has no \$dff"
    if grep -q '"type": "SB_' "${design}"; then
        fail "${design} was synthesized"
    fi

    # What synthesis rewrites: the pad is released, which is a `z` constant.
    grep -q '"z"' "${design}" || fail "${design} lost the release of the pad"

    if grep -n -E 'bazel-out|["|]/[A-Za-z0-9_]' "${design}" >&2; then
        fail "${design} names where the build ran"
    fi
done

# `flatten` decides whether `pad_driver` is still a cell.
grep -q '"type": "pad_driver"' "${HIERARCHY}" || fail "the hierarchy was not kept"
if grep -q '"type": "pad_driver"' "${FLAT}"; then
    fail "the design was not flattened"
fi
