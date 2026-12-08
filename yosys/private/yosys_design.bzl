"""The `yosys_design` rule implementation."""

load(":common.bzl", "DESIGN_ATTRS", "add_write_commands", "read_design")
load(":providers.bzl", "YosysDesignInfo")
load(":utils.bzl", "TOOLCHAIN_TYPE")

def _yosys_design_impl(ctx):
    design = read_design(ctx, "yosys_design")
    args = design.args

    # `hierarchy` without `-check`, so that a cell of a device the design
    # instantiates by name stays a cell without a definition.
    args.add("-p", "hierarchy -top " + design.top)
    args.add("-p", "proc")
    if ctx.attr.flatten:
        args.add("-p", "flatten")

    designs = add_write_commands(ctx, "yosys_design", args)

    if design.log:
        args.add("-l", design.log)

    ctx.actions.run(
        executable = design.toolchain.yosys,
        arguments = [args],
        inputs = design.inputs,
        outputs = designs.values() + ([design.log] if design.log else []),
        env = design.toolchain.env,
        # Every file path reaches Yosys through `Args`, so Bazel can rewrite
        # them under `--experimental_output_paths=strip`.
        execution_requirements = {"supports-path-mapping": ""},
        mnemonic = "YosysElaborate",
        progress_message = "Elaborating %{label}",
        toolchain = TOOLCHAIN_TYPE,
    )

    return [
        DefaultInfo(files = depset(designs.values())),
        OutputGroupInfo(
            log = depset([design.log] if design.log else []),
        ),
        YosysDesignInfo(
            blif = designs.get("blif"),
            json = designs.get("json"),
            rtlil = designs.get("rtlil"),
            top = design.top,
            verilog = designs.get("verilog"),
        ),
    ]

yosys_design = rule(
    implementation = _yosys_design_impl,
    doc = """Elaborates a `verilog_library` or `vhdl_library` with [Yosys](https://yosyshq.net/yosys/), without synthesizing it.

The transitive sources of `module` are read the way `yosys_netlist` reads them.
Then the hierarchy under the top module is resolved (`hierarchy -top`), the
processes are converted (`proc`) and, unless `flatten` is off, the design is
flattened. The result is written in each of `formats`.

```python
load("@rules_verilog//verilog:verilog_library.bzl", "verilog_library")
load("@rules_yosys//yosys:yosys_design.bzl", "yosys_design")

verilog_library(
    name = "counter",
    srcs = ["counter.v"],
    top_module = "counter",
)

yosys_design(
    name = "counter_design",
    module = ":counter",
)
```

`bazel build //:counter_design` writes `counter_design.json`: the design in
the word-level cells of Yosys (`$add`, `$mux`, `$dff`, ...) and not those of
a device. It is for checks that need what the sources say, which synthesis
rewrites, such as which pins a design can release.

Read it by the names of ports and of cell types. The names Yosys generates,
the ones that start with `$`, and the numbers of the bits change between
releases of Yosys.""",
    attrs = DESIGN_ATTRS | {
        "flatten": attr.bool(
            doc = "Whether to flatten the design into its top module. Off, every module under the top is kept as a module of its own.",
            default = True,
        ),
        "formats": attr.string_list(
            doc = "The formats to write, any of `json` (`<name>.json`), `verilog` (`<name>.v`), `rtlil` (`<name>.il`) and `blif` (`<name>.blif`).",
            default = ["json"],
        ),
    },
    provides = [YosysDesignInfo],
    toolchains = [TOOLCHAIN_TYPE],
)
