# rules_yosys

Bazel rules for [Yosys](https://yosyshq.net/yosys/), synthesizing `verilog_library` targets to netlists.

Documentation is hosted at:

**<https://hw-bzl.github.io/rules_yosys/>**

## Quickstart

```python
# MODULE.bazel
bazel_dep(name = "rules_yosys", version = "0.0.1")
bazel_dep(name = "rules_verilog", version = "1.4.3")
```

```python
# BUILD.bazel
load("@rules_verilog//verilog:verilog_library.bzl", "verilog_library")
load("@rules_yosys//yosys:yosys_synth.bzl", "yosys_synth")

verilog_library(
    name = "counter",
    srcs = ["counter.v"],
    top_module = "counter",
)

yosys_synth(
    name = "counter_synth",
    module = ":counter",
)
```

See [CONTRIBUTING.md](CONTRIBUTING.md) to work on the rules.
