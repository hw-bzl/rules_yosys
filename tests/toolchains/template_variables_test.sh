#!/usr/bin/env bash
# Checks the "Make variables" of `//yosys:current_yosys_toolchain`.
#
# Args:
#   $1: `$(YOSYS_RLOCATIONPATH)`.
#   $2: a netlist a genrule wrote with `$(YOSYS)`.

set -euo pipefail

RLOCATIONPATH="${1:?rlocationpath required}"
NETLIST="${2:?netlist required}"

fail() {
    echo "ERROR: $1" >&2
    exit 1
}

grep -q '"type": "SB_' "${NETLIST}" || fail "the genrule did not synthesize with \$(YOSYS)"

YOSYS="${RUNFILES_DIR:-${TEST_SRCDIR}}/${RLOCATIONPATH}"
[[ -x "${YOSYS}" ]] || fail "no yosys at ${RLOCATIONPATH} in the runfiles"
"${YOSYS}" -V | grep -q '^Yosys ' || fail "${RLOCATIONPATH} is not yosys"
