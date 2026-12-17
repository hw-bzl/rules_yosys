"""The `yosys_toolchain` rule implementation."""

load(":frontends.bzl", "DEFAULT_FRONTEND", "FRONTENDS", "VHDL_FRONTENDS")
load(":providers.bzl", "YosysToolchainInfo")

def _rlocationpath(file, workspace_name):
    """The path `file` is found by in a runfiles tree."""
    if file.short_path.startswith("../"):
        return file.short_path[len("../"):]
    return "{}/{}".format(workspace_name, file.short_path)

def _yosys_toolchain_impl(ctx):
    toolchain_info = YosysToolchainInfo(
        args = ctx.attr.args,
        data = ctx.attr.yosys[DefaultInfo].default_runfiles.files,
        env = ctx.attr.env,
        frontend = ctx.attr.frontend,
        plugins = depset(ctx.files.plugins),
        vhdl_frontend = ctx.attr.vhdl_frontend,
        yosys = ctx.attr.yosys[DefaultInfo].files_to_run,
    )
    make_variables = platform_common.TemplateVariableInfo({
        "YOSYS": ctx.executable.yosys.path,
        "YOSYS_RLOCATIONPATH": _rlocationpath(ctx.executable.yosys, ctx.workspace_name),
    })
    return [
        platform_common.ToolchainInfo(
            yosys = toolchain_info,
            label = ctx.label,
            make_variables = make_variables,
        ),
        make_variables,
    ]

yosys_toolchain = rule(
    implementation = _yosys_toolchain_impl,
    doc = """Declares a Yosys toolchain by binding the `yosys` executable.

Anything Bazel can `exec` that takes the `yosys` command line works: a build
from source, a prebuilt binary such as the one in the OSS CAD Suite, a wrapper
script. The passes available to `yosys_netlist` (`synth_ice40`, `synth_xilinx`,
...) are whatever that executable was built with.

rules_yosys registers a toolchain for the `yosys` module from the Bazel
Central Registry, so declaring one is only needed to synthesize with
something else.

```python
load("@rules_yosys//yosys:yosys_toolchain.bzl", "yosys_toolchain")

yosys_toolchain(
    name = "yosys_toolchain_def",
    yosys = ":my_yosys",
)

toolchain(
    name = "yosys_toolchain",
    toolchain = ":yosys_toolchain_def",
    toolchain_type = "@rules_yosys//yosys:toolchain_type",
)
```""",
    attrs = {
        "args": attr.string_list(
            doc = "Extra `yosys` flags for every action that resolves this toolchain, such as `-x <feature>`. They come ahead of the flags a rule adds.",
        ),
        "env": attr.string_dict(
            doc = "Extra env vars applied to every action that resolves this toolchain.",
            default = {},
        ),
        "frontend": attr.string(
            doc = "The frontend rules read Verilog sources with unless they name one. See the `frontend` of `yosys_netlist` for the choices. Anything but `verilog` has to be in `yosys` or in `plugins`.",
            default = DEFAULT_FRONTEND,
            values = FRONTENDS,
        ),
        "plugins": attr.label_list(
            doc = "Plugins to load into every `yosys` run, each a file `yosys -m` takes. A plugin has to be built against the same Yosys as `yosys`.",
            allow_files = True,
            cfg = "exec",
        ),
        "vhdl_frontend": attr.string(
            doc = "The frontend rules read VHDL sources with unless they name one. See the `vhdl_frontend` of `yosys_netlist` for the choices. It has to be in `yosys` or in `plugins`. Empty, the default, for a toolchain that cannot read VHDL: a design with VHDL is then an error.",
            values = [""] + VHDL_FRONTENDS,
        ),

        # `allow_files` admits a plain file, such as a prebuilt binary. It is
        # not `allow_single_file`, which would reject wrappers such as
        # `sh_binary`, whose runfiles `files_to_run` exists to carry.
        "yosys": attr.label(
            doc = "The `yosys` executable.",
            allow_files = True,
            executable = True,
            cfg = "exec",
            mandatory = True,
        ),
    },
)
