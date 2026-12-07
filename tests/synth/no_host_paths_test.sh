#!/usr/bin/env bash
# Checks that no netlist names where the build ran: no absolute path and no
# output directory of Bazel. The sources of these netlists are all source
# files, so the only such names would be of the share directory of Yosys.
#
# Args:
#   the netlists.

set -euo pipefail

STATUS=0
SHARE=0
for netlist in "$@"; do
    # A file name is a string of its own or one side of a `|` in a `src`
    # attribute, so an absolute one follows a quote or a `|`.
    if grep -n -m 3 -E '["|]/[A-Za-z0-9_]' "${netlist}" >&2; then
        echo "ERROR: ${netlist} names a file by an absolute path" >&2
        STATUS=1
    fi
    if grep -n -m 3 -F 'bazel-out' "${netlist}" >&2; then
        echo "ERROR: ${netlist} names a file in an output directory" >&2
        STATUS=1
    fi
    # A file of the share directory goes by `+/<path>`.
    if grep -q -E '["|]\+/' "${netlist}"; then
        SHARE=1
    fi
done

# The checks above are only worth something while the netlists do name files
# of the share directory.
if [[ "${SHARE}" == 0 ]]; then
    echo "ERROR: no netlist names a file of the share directory" >&2
    STATUS=1
fi

exit "${STATUS}"
