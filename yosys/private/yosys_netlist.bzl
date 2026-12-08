"""The `yosys_netlist` rule implementation."""

load(":common.bzl", "DESIGN_ATTRS", "add_write_commands", "read_design")
load(":providers.bzl", "YosysNetlistInfo")
load(":utils.bzl", "TOOLCHAIN_TYPE")

def _yosys_netlist_impl(ctx):
    design = read_design(ctx, "yosys_netlist")
    args = design.args
    log = design.log
    toolchain = design.toolchain
    top = design.top

    args.add("-p", " ".join([ctx.attr.synth_command, "-top", top] + ctx.attr.synth_args))

    netlists = add_write_commands(ctx, "yosys_netlist", args)

    outputs = netlists.values() + ([log] if log else [])

    reports = {}
    if ctx.attr.reports:
        # The process wrapper runs Yosys and then each reporter, which reads
        # the log and the netlists and writes one report.
        wrapper_args = ctx.actions.args()
        if log:
            wrapper_args.add("--log", log)
        wrapper_args.add("--env=YOSYS_TOP=" + top)
        for fmt, netlist in netlists.items():
            wrapper_args.add(netlist, format = "--env=YOSYS_{}=%s".format(fmt.upper()))
        reporters = []
        for reporter, name in ctx.attr.reports.items():
            files_to_run = reporter[DefaultInfo].files_to_run
            if not files_to_run.executable:
                fail("yosys_netlist {}: the reporter `{}` is not executable.".format(ctx.label, reporter.label))
            if name in reports:
                fail("yosys_netlist {}: two reporters write `{}`.".format(ctx.label, name))
            out = ctx.actions.declare_file("{}.{}".format(ctx.label.name, name))
            wrapper_args.add("--reporter")
            wrapper_args.add(files_to_run.executable)
            wrapper_args.add(out)
            reporters.append(files_to_run)
            reports[name] = out
        wrapper_args.add("--")
        wrapper_args.add(toolchain.yosys.executable)
        executable = ctx.executable._process_wrapper
        arguments = [wrapper_args, args]
        tools = [toolchain.yosys] + reporters
    else:
        if log:
            args.add("-l", log)
        executable = toolchain.yosys
        arguments = [args]
        tools = []

    ctx.actions.run(
        executable = executable,
        arguments = arguments,
        inputs = design.inputs,
        tools = tools,
        outputs = outputs + reports.values(),
        env = toolchain.env,
        # Every file path reaches Yosys through `Args`, so Bazel can rewrite
        # them under `--experimental_output_paths=strip`.
        execution_requirements = {"supports-path-mapping": ""},
        mnemonic = "YosysSynth",
        progress_message = "Synthesizing %{label}",
        toolchain = TOOLCHAIN_TYPE,
    )

    return [
        DefaultInfo(files = depset(netlists.values())),
        OutputGroupInfo(
            log = depset([log] if log else []),
            reports = depset(reports.values()),
        ),
        YosysNetlistInfo(
            blif = netlists.get("blif"),
            json = netlists.get("json"),
            reports = reports,
            rtlil = netlists.get("rtlil"),
            top = top,
            verilog = netlists.get("verilog"),
        ),
    ]

yosys_netlist = rule(
    implementation = _yosys_netlist_impl,
    doc = """Synthesizes a `verilog_library` or `vhdl_library` to a netlist with [Yosys](https://yosyshq.net/yosys/).

The transitive sources of `module` are read with the `frontend` (and the
`vhdl_frontend`, for VHDL), then
`synth_command` is run on its top module and the result is written in each of
`formats`.

```python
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

`bazel build //:counter_netlist` writes `counter_netlist.json`. The Yosys log is
only written with `--@rules_yosys//yosys/settings:log`, to the `log` output
group, since it is not the same from one run to the next.

`reports` runs executables of yours once Yosys is done, each writing one
report from the log and the netlists:

```python
yosys_netlist(
    name = "counter_netlist",
    module = ":counter",
    reports = {":cell_report": "cells.txt"},
)
```

That writes `counter_netlist.cells.txt`, in the `reports` output group. A
reporter is run without arguments and with these environment variables:

| Variable | Value |
|---|---|
| `YOSYS_REPORT` | the file to write |
| `YOSYS_LOG` | the Yosys log |
| `YOSYS_TOP` | the name of the top module |
| `YOSYS_JSON`, `YOSYS_VERILOG`, `YOSYS_RTLIL`, `YOSYS_BLIF` | the netlist in that format, for each of `formats` |

The log is why reporters exist. It is not the same from one run to the next,
so it is not an output, but a reporter can read it and keep what is.

To target a device, name the pass for it, provided the `yosys` of the
toolchain has it:

```python
yosys_netlist(
    name = "counter_ice40",
    module = ":counter",
    synth_args = ["-dsp"],
    synth_command = "synth_ice40",
)
```""",
    attrs = DESIGN_ATTRS | {
        "formats": attr.string_list(
            doc = "The netlist formats to write, any of `json` (`<name>.json`), `verilog` (`<name>.v`), `rtlil` (`<name>.il`) and `blif` (`<name>.blif`).",
            default = ["json"],
        ),
        "reports": attr.label_keyed_string_dict(
            doc = "Reporters to run once Yosys is done, as `EXECUTABLE: NAME`. Each writes the one file `<name>.NAME` from the log and the netlists; see above for the environment it is run with. The reports are in the `reports` output group and on `YosysNetlistInfo`. Whether a report is the same from run to run is up to its reporter.",
            cfg = "exec",
        ),
        "synth_args": attr.string_list(
            doc = "Extra flags for `synth_command`, such as `-flatten`.",
        ),
        "synth_command": attr.string(
            doc = "The Yosys synthesis pass to run. It is given `-top`. The generic `synth` is in every Yosys; device passes such as `synth_ice40` or `synth_xilinx` depend on how the `yosys` of the toolchain was built.",
            default = "synth",
        ),
        "_process_wrapper": attr.label(
            default = Label("//yosys/private/process_wrapper"),
            executable = True,
            cfg = "exec",
        ),
    },
    provides = [YosysNetlistInfo],
    toolchains = [TOOLCHAIN_TYPE],
)
