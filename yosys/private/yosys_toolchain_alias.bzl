"""The `yosys_toolchain_alias` rule implementation."""

load(":utils.bzl", "TOOLCHAIN_TYPE")

def _yosys_toolchain_alias_impl(ctx):
    toolchain = ctx.toolchains[TOOLCHAIN_TYPE]
    info = toolchain.yosys

    # Yosys looks for its share directory and yosys-abc beside itself, so
    # they come with the executable.
    files = depset(
        [info.yosys.executable],
        transitive = [info.data, info.plugins],
    )
    providers = [
        toolchain,
        DefaultInfo(
            files = files,
            runfiles = ctx.runfiles(transitive_files = files),
        ),
    ]

    # A toolchain from a rule other than `yosys_toolchain` may have none.
    make_variables = getattr(toolchain, "make_variables", None)
    if make_variables:
        providers.append(make_variables)
    return providers

yosys_toolchain_alias = rule(
    implementation = _yosys_toolchain_alias_impl,
    doc = "The Yosys toolchain resolved for the target, for rules that take a label: its files, and `$(YOSYS)` and `$(YOSYS_RLOCATIONPATH)` for the attributes subject to \"Make variable\" substitution.",
    toolchains = [TOOLCHAIN_TYPE],
)
