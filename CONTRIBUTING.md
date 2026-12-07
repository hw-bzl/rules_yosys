# Contributing

The only tools needed are Bazel and Docker.

## Build and test

```
bazel test //...
```

The first build compiles Yosys from source, which takes a few minutes.

The example is its own module:

```
cd examples/simple && bazel test //...
```

## Presubmit checks

Buildifier runs in the image built from `tools/presubmit/Dockerfile`. CI runs the same script.

```
tools/presubmit/run.sh        # check
tools/presubmit/run.sh --fix  # apply the formatter
```

## Updating Yosys

The registered toolchain is the `yosys` module in `MODULE.bazel`. Bump its version and run the tests.

## Updating Buildifier

Buildifier is pinned in `tools/presubmit/Dockerfile`. A bump needs the checksums of the new release for both architectures.

## Releasing

Bump `VERSION` in `version.bzl` and the `version` in `MODULE.bazel` together. Merging that to `main` runs `.github/workflows/release.yaml`.
