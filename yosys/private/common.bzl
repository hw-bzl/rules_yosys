"""What the rules that run Yosys on a design have in common."""

load("@bazel_skylib//rules:common_settings.bzl", "BuildSettingInfo")
load("@rules_verilog//verilog:defs.bzl", "VerilogInfo")
load("@rules_vhdl//vhdl:defs.bzl", "VhdlInfo")
load(":frontends.bzl", "FRONTENDS", "VHDL_FRONTENDS", "add_read_commands", "check_frontends")
load(":providers.bzl", "YosysBlackboxInfo")
load(":utils.bzl", "TOOLCHAIN_TYPE")

# Format -> (output extension, Yosys backend command).
_FORMATS = {
    "blif": ("blif", "write_blif"),
    "json": ("json", "write_json"),
    "rtlil": ("il", "write_rtlil"),
    "verilog": ("v", "write_verilog"),
}

# `resource_set` takes a top-level function, which cannot see the attributes
# of the rule. So there is one for each value `threads` can have.
def _cpu_2(_os, _inputs):
    return {"cpu": 2}

def _cpu_4(_os, _inputs):
    return {"cpu": 4}

def _cpu_8(_os, _inputs):
    return {"cpu": 8}

def _cpu_16(_os, _inputs):
    return {"cpu": 16}

def _cpu_32(_os, _inputs):
    return {"cpu": 32}

# Threads -> what the action reserves. One thread is what Bazel reserves for
# an action anyway.
_RESOURCE_SETS = {
    1: None,
    2: _cpu_2,
    4: _cpu_4,
    8: _cpu_8,
    16: _cpu_16,
    32: _cpu_32,
}

# The attributes that say which design to read and how.
DESIGN_ATTRS = {
    "blackboxes": attr.label_list(
        doc = "The `yosys_blackbox` targets of the modules the design instantiates that Yosys is not to build, such as the primitives of a device. They stay in what Yosys writes as cells that have no contents. A source file that `module` reaches as well is read as a blackbox only.",
        providers = [YosysBlackboxInfo],
    ),
    "data": attr.label_list(
        doc = "Files chosen for this target that `defines` points at with `$(execpath ...)`, such as the image a memory is loaded with. They are inputs of the action but are not read as Verilog. A file the sources always read belongs in the `data` of their library.",
        allow_files = True,
    ),
    "defines": attr.string_dict(
        doc = "Preprocessor defines, as `NAME: VALUE`, on top of the `defines` of the libraries, which they override. An empty value defines `NAME` alone. Values are subject to location expansion against `data`.",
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
    "threads": attr.int(
        doc = "The most threads Yosys may use. The action reserves as many cores, so that Bazel does not run more at once than the machine has.",
        default = 1,
        values = [1, 2, 4, 8, 16, 32],
    ),
    "vhdl_frontend": attr.string(
        doc = "The frontend that reads the VHDL sources: `ghdl` (the ghdl-yosys-plugin, for designs that are VHDL only) or `verific` (which reads a mixed design when `frontend` is `verific` too). Defaults to the `vhdl_frontend` of the toolchain. It is an error for the design to have VHDL when neither names one.",
        values = [""] + VHDL_FRONTENDS,
    ),
    "_log": attr.label(
        default = Label("//yosys/settings:log"),
        providers = [BuildSettingInfo],
    ),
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
        `struct(srcs, blackboxes, blackbox_modules, hdrs, includes, data,
        defines, vhdl_defines, vhdl_libraries, top)`. `srcs` and
        `blackboxes` are lists of files, the first without the files of the
        second, `blackbox_modules` is a list of names, and the other
        Verilog fields are depsets, but for `defines`, a list of
        `(library, dict)` for each library that has some; `vhdl_defines` is
        the names of the VHDL libraries that have some; `vhdl_libraries` is
        a list of `struct(library, standard, srcs)`; `top` is the top module
        the library names, or empty.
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

    cells = depset(
        transitive = [target[YosysBlackboxInfo].libraries for target in ctx.attr.blackboxes],
        order = "postorder",
    ).to_list()
    blackbox_modules = depset(
        transitive = [target[YosysBlackboxInfo].modules for target in ctx.attr.blackboxes],
    ).to_list()

    # `preorder` keeps the libraries in the order they are listed. The
    # sources are flattened so that a design without Verilog is known to be
    # one.
    blackboxes = depset(transitive = [lib.srcs for lib in cells], order = "preorder").to_list()
    srcs = depset(transitive = [lib.srcs for lib in verilog], order = "preorder").to_list()

    # A library the design depends on can be a blackbox too, and Yosys is to
    # read it once.
    if blackboxes:
        seen = {src: True for src in blackboxes}
        srcs = [src for src in srcs if src not in seen]

    # The headers, search paths, data and defines of a blackbox library are
    # those of the design.
    verilog = verilog + cells

    return struct(
        srcs = srcs,
        blackboxes = blackboxes,
        blackbox_modules = blackbox_modules,
        hdrs = depset(transitive = [lib.hdrs for lib in verilog]),
        includes = depset(transitive = [lib.includes for lib in verilog]),
        data = depset(transitive = [lib.data for lib in verilog + vhdl]),
        defines = [(lib.library, lib.defines) for lib in verilog if lib.defines],
        vhdl_defines = [lib.library for lib in vhdl if lib.defines],
        vhdl_libraries = [
            struct(library = lib.library, standard = lib.standard, srcs = lib.srcs)
            for lib in vhdl
            if lib.srcs
        ],
        top = top,
    )

def read_design(ctx, kind):
    """Start the Yosys command line of a rule with `DESIGN_ATTRS`, up to the design being read.

    Args:
        ctx: The rule's context object.
        kind: The name of the rule, for error messages.

    Returns:
        `struct(args, env, execution_requirements, inputs, log, resource_set,
        toolchain, top)`: the `Args` to add commands to, the environment,
        execution requirements, inputs and `resource_set` of the action,
        the log file to write or None, the `YosysToolchainInfo` and the
        name of the top module.
    """
    toolchain = ctx.toolchains[TOOLCHAIN_TYPE].yosys_info

    libs = _collect_module(ctx)
    top = ctx.attr.module_top or libs.top
    if not top:
        fail("{} {}: set `module_top`, `{}` does not name a top module.".format(
            kind,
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
        has_blackboxes = bool(libs.blackboxes),
        has_blackbox_modules = bool(libs.blackbox_modules),
    )
    if problem:
        fail("{} {}: `{}` cannot be read with the toolchain `{}`: {}.".format(
            kind,
            ctx.label,
            ctx.attr.module.label,
            ctx.toolchains[TOOLCHAIN_TYPE].label,
            problem,
        ))

    args = ctx.actions.args()

    # Only warnings and errors reach the console, and the `args` of the
    # toolchain can keep the warnings out too. The log has everything,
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

    if libs.vhdl_defines:
        fail("{} {}: the VHDL library `{}` has `defines`, and no VHDL frontend here can be given conditional analysis identifiers.".format(
            kind,
            ctx.label,
            libs.vhdl_defines[0],
        ))

    # A macro is defined for everything Yosys reads, so the ones of every
    # library apply to the whole design, and two libraries cannot disagree
    # on one. The ones of this target are the last word.
    macros = {}
    owners = {}
    for library, library_defines in libs.defines:
        for name, value in library_defines.items():
            if macros.get(name, value) != value:
                fail("{} {}: the libraries `{}` and `{}` define `{}` differently.".format(
                    kind,
                    ctx.label,
                    owners[name],
                    library,
                    name,
                ))
            macros[name] = value
            owners[name] = library
    for name, value in ctx.attr.defines.items():
        macros[name] = ctx.expand_location(value, targets = ctx.attr.data)

    defines = []
    for name, value in macros.items():
        if " " in value:
            fail("{} {}: the value of define `{}` has a space, which a Yosys command cannot carry.".format(
                kind,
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
        blackboxes = libs.blackboxes,
        blackbox_modules = libs.blackbox_modules,
    )

    inputs = depset(
        libs.srcs + libs.blackboxes + ctx.files.data,
        # Yosys looks for its share directory and yosys-abc beside itself.
        # As inputs they are staged there, where the runfiles of the
        # executable alone would only put them in its runfiles tree.
        transitive = [libs.hdrs, libs.data, toolchain.plugins, toolchain.data] +
                     [library.srcs for library in libs.vhdl_libraries],
    )

    # Yosys sizes its thread pool from the cores of the machine unless it is
    # told otherwise, where Bazel has reserved one core for the action.
    env = toolchain.env | {"YOSYS_MAX_THREADS": str(ctx.attr.threads)}

    # Every file reaches Yosys through `Args`, so Bazel can rewrite its path
    # under `--experimental_output_paths=strip`. The value of a define is a
    # string, though, and one that names a file would keep the path it was
    # written with. So a design with defines is left out of path mapping.
    execution_requirements = {} if macros else {"supports-path-mapping": ""}

    return struct(
        args = args,
        env = env,
        execution_requirements = execution_requirements,
        inputs = inputs,
        log = log,
        resource_set = _RESOURCE_SETS[ctx.attr.threads],
        toolchain = toolchain,
        top = top,
    )

def add_write_commands(ctx, kind, args):
    """Add the commands that write the current design in each of `ctx.attr.formats`.

    Args:
        ctx: The rule's context object.
        kind: The name of the rule, for error messages.
        args: The `Args` to add the commands to.

    Returns:
        dict[str, File]: the file declared for each format.
    """
    if not ctx.attr.formats:
        fail("{} {}: `formats` is empty, there is nothing to write.".format(kind, ctx.label))

    outputs = {}
    for fmt in ctx.attr.formats:
        if fmt not in _FORMATS:
            fail("{} {}: unknown format `{}`, expected one of {}.".format(
                kind,
                ctx.label,
                fmt,
                sorted(_FORMATS.keys()),
            ))
        extension, command = _FORMATS[fmt]
        out = ctx.actions.declare_file("{}.{}".format(ctx.label.name, extension))
        args.add("-p")
        args.add(out, format = command + " %s")
        outputs[fmt] = out
    return outputs
