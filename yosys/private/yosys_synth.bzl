"""The `yosys_synth` rule implementation."""

load("@bazel_skylib//rules:common_settings.bzl", "BuildSettingInfo")
load("@rules_verilog//verilog:defs.bzl", "VerilogInfo")
load("@rules_vhdl//vhdl:defs.bzl", "VhdlInfo")
load(":frontends.bzl", "FRONTENDS", "VHDL_FRONTENDS", "add_read_commands", "check_frontends")
load(":providers.bzl", "YosysNetlistInfo")
load(":utils.bzl", "TOOLCHAIN_TYPE")

# Netlist format -> (output extension, Yosys backend command).
_FORMATS = {
    "blif": ("blif", "write_blif"),
    "json": ("json", "write_json"),
    "rtlil": ("il", "write_rtlil"),
    "verilog": ("v", "write_verilog"),
}

def _collect_module(ctx):
    """Flatten the module into dependency-first Verilog and VHDL file sets.

    The dependency depsets of `VerilogInfo` and `VhdlInfo` are postorder, so
    visiting them ahead of the library's own files puts every definition in
    front of its users. Yosys resolves modules late, but a SystemVerilog
    package has to be read before the files that import it, and a VHDL unit
    before the ones that use it.

    Args:
        ctx: The rule's context object.

    Returns:
        `struct(srcs, hdrs, includes, data, vhdl_libraries, top)`. `srcs` is
        a list of files and the other Verilog fields are depsets;
        `vhdl_libraries` is a list of `struct(library, standard, srcs)`;
        `top` is the top module the library names, or empty.
    """
    module = ctx.attr.module
    if VerilogInfo in module:
        info = module[VerilogInfo]
        top = info.top_module
        vhdl = info.vhdl_deps.to_list()
        verilog = info.deps.to_list() + [info]
    else:
        info = module[VhdlInfo]
        top = info.top_entity
        vhdl = info.deps.to_list() + [info]
        verilog = []

    # The Verilog that VHDL instantiates goes ahead of the Verilog that
    # reached it.
    verilog = [lib for vhdl_lib in vhdl for lib in vhdl_lib.verilog_deps.to_list()] + verilog

    # `preorder` keeps the libraries in the order they are listed. The
    # sources are flattened so that a design without Verilog is known to be
    # one.
    return struct(
        srcs = depset(transitive = [lib.srcs for lib in verilog], order = "preorder").to_list(),
        hdrs = depset(transitive = [lib.hdrs for lib in verilog]),
        includes = depset(transitive = [lib.includes for lib in verilog]),
        data = depset(transitive = [lib.data for lib in verilog + vhdl]),
        vhdl_libraries = [
            struct(library = lib.library, standard = lib.standard, srcs = lib.srcs)
            for lib in vhdl
            if lib.srcs
        ],
        top = top,
    )

def _yosys_synth_impl(ctx):
    toolchain = ctx.toolchains[TOOLCHAIN_TYPE].yosys_info

    if not ctx.attr.formats:
        fail("yosys_synth {}: `formats` is empty, there is nothing to write.".format(ctx.label))
    for fmt in ctx.attr.formats:
        if fmt not in _FORMATS:
            fail("yosys_synth {}: unknown format `{}`, expected one of {}.".format(
                ctx.label,
                fmt,
                sorted(_FORMATS.keys()),
            ))

    libs = _collect_module(ctx)
    top = ctx.attr.module_top or libs.top
    if not top:
        fail("yosys_synth {}: set `module_top`, `{}` does not name a top module.".format(
            ctx.label,
            ctx.attr.module.label,
        ))

    frontend = ctx.attr.frontend or toolchain.frontend
    vhdl_frontend = ctx.attr.vhdl_frontend or toolchain.vhdl_frontend
    problem = check_frontends(
        frontend = frontend,
        vhdl_frontend = vhdl_frontend,
        has_verilog = bool(libs.srcs),
        has_vhdl = bool(libs.vhdl_libraries),
    )
    if problem:
        fail("yosys_synth {}: `{}` cannot be read with the toolchain `{}`: {}.".format(
            ctx.label,
            ctx.attr.module.label,
            ctx.toolchains[TOOLCHAIN_TYPE].label,
            problem,
        ))

    args = ctx.actions.args()

    # Only warnings and errors reach the console. The log has everything,
    # but it is not the same from one run to the next: `-T` leaves out the
    # footer with the time and memory of the run, and ABC still reports the
    # time it took. So it is only an output when `//yosys/settings:log` asks
    # for it. Reporters get to read it either way.
    args.add("-q")
    args.add("-T")
    log = None
    if ctx.attr._log[BuildSettingInfo].value:
        log = ctx.actions.declare_file(ctx.label.name + ".log")
    args.add_all(toolchain.args)
    args.add_all(toolchain.plugins, before_each = "-m")

    defines = []
    for name, value in ctx.attr.defines.items():
        value = ctx.expand_location(value, targets = ctx.attr.data)
        if " " in value:
            fail("yosys_synth {}: the value of define `{}` has a space, which a Yosys command cannot carry.".format(
                ctx.label,
                name,
            ))
        defines.append("{}={}".format(name, value) if value else name)

    add_read_commands(
        frontend = frontend,
        vhdl_frontend = vhdl_frontend,
        args = args,
        srcs = libs.srcs,
        hdrs = libs.hdrs,
        includes = libs.includes,
        defines = defines,
        vhdl_libraries = libs.vhdl_libraries,
        top = top,
    )

    args.add("-p", " ".join([ctx.attr.synth_command, "-top", top] + ctx.attr.synth_args))

    netlists = {}
    for fmt in ctx.attr.formats:
        extension, command = _FORMATS[fmt]
        out = ctx.actions.declare_file("{}.{}".format(ctx.label.name, extension))
        args.add("-p")
        args.add(out, format = command + " %s")
        netlists[fmt] = out

    inputs = depset(
        libs.srcs + ctx.files.data,
        # Yosys looks for its share directory and yosys-abc beside itself.
        # As inputs they are staged there, where the runfiles of the
        # executable alone would only put them in its runfiles tree.
        transitive = [libs.hdrs, libs.data, toolchain.plugins, toolchain.data] +
                     [library.srcs for library in libs.vhdl_libraries],
    )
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
                fail("yosys_synth {}: the reporter `{}` is not executable.".format(ctx.label, reporter.label))
            if name in reports:
                fail("yosys_synth {}: two reporters write `{}`.".format(ctx.label, name))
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
        inputs = inputs,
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

yosys_synth = rule(
    implementation = _yosys_synth_impl,
    doc = """Synthesizes a `verilog_library` or `vhdl_library` to a netlist with [Yosys](https://yosyshq.net/yosys/).

The transitive sources of `module` are read with the `frontend` (and the
`vhdl_frontend`, for VHDL), then
`synth_command` is run on its top module and the result is written in each of
`formats`.

```python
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

`bazel build //:counter_synth` writes `counter_synth.json`. The Yosys log is
only written with `--@rules_yosys//yosys/settings:log`, to the `log` output
group, since it is not the same from one run to the next.

`reports` runs executables of yours once Yosys is done, each writing one
report from the log and the netlists:

```python
yosys_synth(
    name = "counter_synth",
    module = ":counter",
    reports = {":cell_report": "cells.txt"},
)
```

That writes `counter_synth.cells.txt`, in the `reports` output group. A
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
yosys_synth(
    name = "counter_ice40",
    module = ":counter",
    synth_args = ["-dsp"],
    synth_command = "synth_ice40",
)
```""",
    attrs = {
        "data": attr.label_list(
            doc = "Extra files the sources read at synthesis time, such as a `.mem` for `$readmemh`. They are inputs of the action but are not read as Verilog. `defines` can point at them with `$(execpath ...)`.",
            allow_files = True,
        ),
        "defines": attr.string_dict(
            doc = "Preprocessor defines, as `NAME: VALUE`. An empty value defines `NAME` alone. Values are subject to location expansion against `data`.",
        ),
        "formats": attr.string_list(
            doc = "The netlist formats to write, any of `json` (`<name>.json`), `verilog` (`<name>.v`), `rtlil` (`<name>.il`) and `blif` (`<name>.blif`).",
            default = ["json"],
        ),
        "frontend": attr.string(
            doc = "The frontend that reads the Verilog sources: `verilog` (`read_verilog`, built into Yosys), `slang` (`read_slang`), `verific` or `systemverilog` (`read_systemverilog`, from the Synlig plugin). All but `verilog` need a `yosys` built with them or a toolchain that loads their plugin. Defaults to the `frontend` of the toolchain.",
            values = [""] + FRONTENDS,
        ),
        "module": attr.label(
            doc = "The `verilog_library` or `vhdl_library` of the top module. Its transitive sources, headers, include paths and data are collected, each library ahead of the ones that depend on it. VHDL anywhere in them needs a `vhdl_frontend`.",
            providers = [[VerilogInfo], [VhdlInfo]],
            mandatory = True,
        ),
        "module_top": attr.string(
            doc = "The name of the top module. Defaults to the `top_module` or `top_entity` of `module`.",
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
        "vhdl_frontend": attr.string(
            doc = "The frontend that reads the VHDL sources: `ghdl` (the ghdl-yosys-plugin, for designs that are VHDL only) or `verific` (which reads a mixed design when `frontend` is `verific` too). Defaults to the `vhdl_frontend` of the toolchain. It is an error for the design to have VHDL when neither names one.",
            values = [""] + VHDL_FRONTENDS,
        ),
        "_log": attr.label(
            default = Label("//yosys/settings:log"),
            providers = [BuildSettingInfo],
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
