#!/usr/bin/env bash
# Checks that the `version` of the `module()` call in MODULE.bazel is the
# VERSION of version.bzl. A release needs the two bumped together.
#
# Args:
#   $1: MODULE.bazel.
#
# Environment:
#   VERSION: the VERSION of version.bzl.

set -euo pipefail

MODULE_BAZEL="${1:?MODULE.bazel required}"
: "${VERSION:?VERSION required}"

# The first `version = "..."` in the file is the one of `module()`, which
# Bazel requires to be the first call.
MODULE_VERSION="$(sed -n 's/^ *version = "\(.*\)",$/\1/p' "${MODULE_BAZEL}" | head -n 1)"

if [[ -z "${MODULE_VERSION}" ]]; then
    echo "ERROR: no version found in ${MODULE_BAZEL}" >&2
    exit 1
fi

if [[ "${MODULE_VERSION}" != "${VERSION}" ]]; then
    echo "ERROR: MODULE.bazel has version ${MODULE_VERSION}, version.bzl has ${VERSION}" >&2
    exit 1
fi
