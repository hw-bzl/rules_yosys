#!/usr/bin/env bash
# Runs the presubmit checks in Docker, so nothing but Docker is needed locally.
# CI runs this same script.
#
# Usage:
#   tools/presubmit/run.sh        check
#   tools/presubmit/run.sh --fix  apply the formatter

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
IMAGE="rules_yosys-presubmit"

docker build --quiet --tag "${IMAGE}" "${SCRIPT_DIR}" >/dev/null

# Running as the invoking user keeps the files the formatter rewrites owned
# by them.
docker run --rm \
    --user "$(id -u):$(id -g)" \
    --volume "${REPO_ROOT}:/work" \
    --workdir /work \
    "${IMAGE}" \
    tools/presubmit/checks.sh "$@"
