"""yosys_blackbox"""

load("@rules_verilog//verilog:defs.bzl", "VerilogInfo")
load(":frontends.bzl", "add_blackbox_commands")
load(":providers.bzl", "YosysBlackboxInfo")
load(":utils.bzl", "TOOLCHAIN_TYPE")

def _check_modules(ctx, libraries):
    """Have Yosys check that the sources declare every one of `modules`.

    A name that is wrong would go unnoticed otherwise: the frontends that are
    told their blackboxes by name build the modules they are not told of.

    Args:
        ctx: The rule's context object.
        libraries: list[VerilogInfo]; the libraries, dependencies first.

    Returns:
        File; what the action writes when the names are right.
    """
    toolchain = ctx.toolchains[TOOLCHAIN_TYPE].yosys_info
    srcs = depset(transitive = [lib.srcs for lib in libraries], order = "preorder")
    hdrs = depset(transitive = [lib.hdrs for lib in libraries])
    defines = {}
    for lib in libraries:
        defines.update(lib.defines)

    args = ctx.actions.args()
    args.add("-q")
    args.add_all(toolchain.args)
    add_blackbox_commands(
        args,
        srcs,
        hdrs,
        depset(transitive = [lib.includes for lib in libraries]),
        ["{}={}".format(name, value) if value else name for name, value in defines.items()],
    )
    args.add_all(ctx.attr.modules, before_each = "-p", format_each = "select -assert-mod-count 1 =%s")

    # Yosys has to write something for the action to have an output.
    marker = ctx.actions.declare_file(ctx.label.name + ".modules.il")
    args.add("-p", "design -reset")
    args.add("-p")
    args.add(marker, format = "write_rtlil %s")

    ctx.actions.run(
        executable = toolchain.yosys,
        arguments = [args],
        inputs = depset(
            transitive = [srcs, hdrs, toolchain.data] + [lib.data for lib in libraries],
        ),
        outputs = [marker],
        env = toolchain.env | {"YOSYS_MAX_THREADS": "1"},
        mnemonic = "YosysBlackboxModules",
        progress_message = "Checking the modules of %{label}",
        # The value of a define is a string that path mapping cannot rewrite.
        execution_requirements = {} if defines else {"supports-path-mapping": ""},
        toolchain = TOOLCHAIN_TYPE,
    )
    return marker

def _yosys_blackbox_impl(ctx):
    infos = []
    for dep in ctx.attr.deps:
        info = dep[VerilogInfo]
        if info.vhdl_deps.to_list():
            fail("yosys_blackbox {}: `{}` depends on VHDL, and only Verilog can be read as blackboxes.".format(
                ctx.label,
                dep.label,
            ))
        infos.append(info)

    libraries = depset(infos, order = "postorder", transitive = [info.deps for info in infos])
    providers = [YosysBlackboxInfo(
        libraries = libraries,
        modules = depset(ctx.attr.modules),
    )]
    if ctx.attr.modules:
        providers.append(OutputGroupInfo(
            _validation = depset([_check_modules(ctx, libraries.to_list())]),
        ))
    return providers

yosys_blackbox = rule(
    implementation = _yosys_blackbox_impl,
    doc = """\
Names Verilog libraries as modules a design instantiates and Yosys is not to build, such as the primitives of a device.

```python
load("@rules_verilog//verilog:verilog_library.bzl", "verilog_library")
load("@rules_yosys//yosys:yosys_blackbox.bzl", "yosys_blackbox")
load("@rules_yosys//yosys:yosys_netlist.bzl", "yosys_netlist")

verilog_library(
    name = "cells",
    srcs = ["cells.v"],
)

verilog_library(
    name = "blinky",
    srcs = ["blinky.v"],
    top_module = "blinky",
    deps = [":cells"],
)

yosys_blackbox(
    name = "cells_blackboxes",
    modules = ["OSC"],
    deps = [":cells"],
)

yosys_netlist(
    name = "blinky_netlist",
    blackboxes = [":cells_blackboxes"],
    module = ":blinky",
)
```

Yosys keeps the ports and parameters of each module and drops what is inside,
so the instances of `OSC` are still cells in what it writes. The libraries
stay ordinary ones: a simulator that reaches `cells` through `deps` reads the
model in it.

It returns `YosysBlackboxInfo` for the `blackboxes` of `yosys_netlist` and
`yosys_design`, which a rule of yours can return too. The only action it has
is a validation: Yosys reads the sources and fails the build when they do not
declare one of `modules`.""",
    attrs = {
        "deps": attr.label_list(
            doc = "The `verilog_library` targets that declare the modules. Their dependencies are blackboxes as well.",
            providers = [VerilogInfo],
            mandatory = True,
        ),
        "modules": attr.string_list(
            doc = "The names of the modules. The `slang` frontend is told its blackboxes by name and needs every one that the design instantiates. The `verilog` frontend does not read them. Each one has to be declared by the sources, which a validation action checks with `read_verilog`.",
        ),
    },
    provides = [YosysBlackboxInfo],
    toolchains = [TOOLCHAIN_TYPE],
)
