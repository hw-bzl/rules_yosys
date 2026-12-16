# rules_yosys

Bazel rules for [Yosys](https://yosyshq.net/yosys/), synthesizing `verilog_library` targets from [rules_verilog](https://github.com/hw-bzl/rules_verilog) to netlists.

The public surface is three rules:

- **`yosys_netlist`** reads the sources of a `verilog_library` or `vhdl_library` and everything it depends on, runs a synthesis pass on its top module and writes the netlist.
- **`yosys_design`** reads the same sources and writes the design as it is before synthesis, for checks that compare the two.
- **`yosys_toolchain`** binds the `yosys` executable. One is registered for you, so most users never declare it.

## Setup

### MODULE.bazel

```python
bazel_dep(name = "rules_yosys", version = "0.0.1")
bazel_dep(name = "rules_verilog", version = "1.5.0")
```

Nothing needs registering. rules_yosys registers a toolchain with no platform constraints for the [`yosys` module](https://registry.bazel.build/modules/yosys) from the Bazel Central Registry, which is built from source. The first build takes a few minutes.

To synthesize with another Yosys, see [Custom toolchains](./toolchains.md).

### Synthesize a design

```python
# BUILD.bazel
load("@rules_verilog//verilog:verilog_library.bzl", "verilog_library")
load("@rules_yosys//yosys:yosys_netlist.bzl", "yosys_netlist")

verilog_library(
    name = "counter",
    srcs = ["counter.v"],
    top_module = "counter",
)

yosys_netlist(
    name = "counter_netlist",
    module = ":counter",
)
```

`bazel build //:counter_netlist` writes `counter_netlist.json`. Yosys errors are printed by the build. Its warnings are not, with the toolchain rules_yosys registers. The full log is not written by default, since it is not the same from one run to the next; see [Settings](./settings.md). To keep what in it does not change, such as the cell counts, use the `reports` of `yosys_netlist`.

A complete, buildable version of this lives in [`examples/simple`](https://github.com/hw-bzl/rules_yosys/tree/main/examples/simple).
