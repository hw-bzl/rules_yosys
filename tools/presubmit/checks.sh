#!/usr/bin/env bash
# The presubmit checks: Starlark formatting and linting.
#
# Runs from the repository root with `buildifier` on PATH. `run.sh` provides
# it through Docker.
#
# Args:
#   --fix: apply the formatter instead of only checking.

set -euo pipefail

FIX=false
if [[ "${1:-}" == "--fix" ]]; then
    FIX=true
fi

# `find` does not follow the `bazel-*` symlinks.
list() {
    find . -name .git -prune -o -type f \( "$@" \) -print0
}

echo "--- buildifier"
BUILDIFIER_MODE="check"
if "${FIX}"; then
    BUILDIFIER_MODE="fix"
fi
list -name '*.bzl' -o -name '*.bazel' -o -name BUILD -o -name WORKSPACE |
    xargs -0 buildifier -lint=warn -warnings=all -mode="${BUILDIFIER_MODE}"

echo "All checks passed."
