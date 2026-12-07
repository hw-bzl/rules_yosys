# The tools the presubmit checks run with. See `run.sh`.
#
# Versions are pinned here so local runs and CI agree.

FROM debian:bookworm-slim

ARG BUILDIFIER_VERSION=8.5.1
ARG BUILDIFIER_SHA256_AMD64=887377fc64d23a850f4d18a077b5db05b19913f4b99b270d193f3c7334b5a9a7
ARG BUILDIFIER_SHA256_ARM64=947bf6700d708026b2057b09bea09abbc3cafc15d9ecea35bb3885c4b09ccd04

RUN apt-get update \
    && apt-get install --yes --no-install-recommends ca-certificates curl \
    && rm -rf /var/lib/apt/lists/*

RUN arch="$(dpkg --print-architecture)" \
    && case "${arch}" in \
        amd64) sha256="${BUILDIFIER_SHA256_AMD64}" ;; \
        arm64) sha256="${BUILDIFIER_SHA256_ARM64}" ;; \
        *) echo "unsupported architecture: ${arch}" >&2; exit 1 ;; \
    esac \
    && curl --fail --silent --show-error --location \
        "https://github.com/bazelbuild/buildtools/releases/download/v${BUILDIFIER_VERSION}/buildifier-linux-${arch}" \
        --output /usr/local/bin/buildifier \
    && echo "${sha256}  /usr/local/bin/buildifier" | sha256sum --check \
    && chmod +x /usr/local/bin/buildifier

# The checks run as the invoking user, who has no home in the image.
ENV HOME=/tmp
