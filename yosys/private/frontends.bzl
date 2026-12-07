"""How each Yosys frontend is told to read a design.

A frontend is the command that reads the sources. Verilog and VHDL each have
their own. Which ones a `yosys` has depends on how it was built and on the
plugins loaded into it; this only knows how to spell the commands.
"""

def _verilog_read(src):
    if src.extension == "sv":
        return "read_verilog -sv " + src.path
    return "read_verilog " + src.path

def _verilog_include(hdr):
    return "verilog_defaults -add -I" + hdr.dirname

def _add_verilog(args, srcs, hdrs, includes, defines, top):
    """`read_verilog`, the frontend built into Yosys.

    It has no top-level `-I`, and the top-level `-D` goes through the `read`
    command that not every build has, so defines and the search path are set
    with `verilog_defaults` ahead of the reads. Each source is read on its own
    so it keeps the dialect its extension implies.

    Args:
        args: The `Args` to add to.
        srcs: depset[File]; the sources, dependencies first.
        hdrs: depset[File]; the headers.
        includes: depset[str]; the include search paths.
        defines: list[str]; `NAME` or `NAME=VALUE`.
        top: str; the top module. Unused, the synthesis pass is given it.
    """
    _ = top  # @unused
    args.add_all(defines, before_each = "-p", format_each = "verilog_defaults -add -D%s")
    args.add_all(includes, before_each = "-p", format_each = "verilog_defaults -add -I%s")
    args.add_all(hdrs, before_each = "-p", map_each = _verilog_include, uniquify = True)
    args.add_all(srcs, before_each = "-p", map_each = _verilog_read)

def _slang_include(hdr):
    return "slang_defaults -add -I " + hdr.dirname

def _add_slang(args, srcs, hdrs, includes, defines, top):
    """`read_slang`, the slang SystemVerilog frontend.

    slang elaborates the whole design in one go, so every source is on one
    `read_slang`. Its options are those of the slang driver; `slang_defaults`
    sets the ones that do not fit on that line.

    Args:
        args: The `Args` to add to.
        srcs: depset[File]; the sources, dependencies first.
        hdrs: depset[File]; the headers.
        includes: depset[str]; the include search paths.
        defines: list[str]; `NAME` or `NAME=VALUE`.
        top: str; the top module.
    """
    args.add_all(defines, before_each = "-p", format_each = "slang_defaults -add -D %s")
    args.add_all(includes, before_each = "-p", format_each = "slang_defaults -add -I %s")
    args.add_all(hdrs, before_each = "-p", map_each = _slang_include, uniquify = True)
    args.add_joined(
        "-p",
        srcs,
        join_with = " ",
        format_joined = "read_slang --top {} %s".format(_escape(top)),
    )

def _verific_read(src):
    if src.extension == "sv":
        return "verific -sv " + src.path
    return "verific -vlog2k " + src.path

def _verific_include(hdr):
    return "verific -vlog-incdir " + hdr.dirname

def _add_verific(args, srcs, hdrs, includes, defines, top):
    """`verific`, the commercial frontend of Tabby CAD builds.

    Sources are analyzed one by one into the work library. `add_read_commands`
    imports the top module once the VHDL is analyzed too.

    Args:
        args: The `Args` to add to.
        srcs: depset[File]; the sources, dependencies first.
        hdrs: depset[File]; the headers.
        includes: depset[str]; the include search paths.
        defines: list[str]; `NAME` or `NAME=VALUE`.
        top: str; the top module. Unused, it is imported later.
    """
    _ = top  # @unused
    args.add_all(defines, before_each = "-p", format_each = "verific -vlog-define %s")
    args.add_all(includes, before_each = "-p", format_each = "verific -vlog-incdir %s")
    args.add_all(hdrs, before_each = "-p", map_each = _verific_include, uniquify = True)
    args.add_all(srcs, before_each = "-p", map_each = _verific_read)

def _systemverilog_include(hdr):
    return "systemverilog_defaults -add -I" + hdr.dirname

def _add_systemverilog(args, srcs, hdrs, includes, defines, top):
    """`read_systemverilog`, the Surelog frontend of the Synlig plugin.

    Like slang, Surelog elaborates the whole design in one go.
    `systemverilog_defaults` sets the options that do not fit on that line,
    which are passed on to Surelog.

    Args:
        args: The `Args` to add to.
        srcs: depset[File]; the sources, dependencies first.
        hdrs: depset[File]; the headers.
        includes: depset[str]; the include search paths.
        defines: list[str]; `NAME` or `NAME=VALUE`.
        top: str; the top module.
    """
    args.add_all(defines, before_each = "-p", format_each = "systemverilog_defaults -add -D%s")
    args.add_all(includes, before_each = "-p", format_each = "systemverilog_defaults -add -I%s")
    args.add_all(hdrs, before_each = "-p", map_each = _systemverilog_include, uniquify = True)
    args.add_joined(
        "-p",
        srcs,
        join_with = " ",
        format_joined = "read_systemverilog --top-module {} %s".format(_escape(top)),
    )

def _escape(value):
    """Escape a string for use in an `Args` format string."""
    return value.replace("%", "%%")

# VHDL standard of rules_vhdl -> the `verific` flag that reads it.
_VERIFIC_VHDL_FLAGS = {
    "": "-vhdl",
    "1993": "-vhdl93",
    "2000": "-vhdl2k",
    "2002": "-vhdl2k",
    "2008": "-vhdl2008",
    "2019": "-vhdl2019",
}

def _add_verific_vhdl(args, libraries, top):
    """VHDL through `verific`, each file into the library it belongs to.

    Args:
        args: The `Args` to add to.
        libraries: list[struct(library, standard, srcs)]; the VHDL libraries,
            dependencies first.
        top: str; the top module. Unused, it is imported later.
    """
    _ = top  # @unused
    for library in libraries:
        args.add_all(
            library.srcs,
            before_each = "-p",
            format_each = "verific -work {} {} %s".format(
                _escape(library.library),
                _VERIFIC_VHDL_FLAGS[library.standard],
            ),
        )

# VHDL standard of rules_vhdl -> the `--std` of GHDL.
_GHDL_STANDARDS = {
    "1993": "93",
    "2000": "00",
    "2002": "02",
    "2008": "08",
    "2019": "19",
}

def _add_ghdl_vhdl(args, libraries, top):
    """VHDL through `ghdl`, the frontend of the ghdl-yosys-plugin.

    One command analyzes every file and elaborates the top entity. `--work`
    switches the library the files after it go into, and the entity is looked
    up in the last one, which is why the libraries are dependencies first.
    GHDL takes one standard for the whole design: the one of the top library.

    Args:
        args: The `Args` to add to.
        libraries: list[struct(library, standard, srcs)]; the VHDL libraries,
            dependencies first.
        top: str; the top entity.
    """
    options = []
    standard = libraries[-1].standard
    if standard:
        options.append("--std=" + _GHDL_STANDARDS[standard])

    # Strings and files side by side, so the files stay ones path mapping can
    # rewrite.
    values = []
    for library in libraries:
        values.append("--work=" + library.library)
        values.extend(library.srcs.to_list())

    args.add_joined(
        "-p",
        values,
        join_with = " ",
        format_joined = "ghdl {}%s -e {}".format(
            _escape("".join([option + " " for option in options])),
            _escape(top),
        ),
        # Two libraries may be told to analyze nothing new, but a `--work`
        # must not be dropped as a duplicate of an earlier one.
        uniquify = False,
    )

# Frontend name -> the function that adds its commands.
_FRONTENDS = {
    "slang": _add_slang,
    "systemverilog": _add_systemverilog,
    "verific": _add_verific,
    "verilog": _add_verilog,
}

# VHDL frontend name -> the function that adds its commands.
_VHDL_FRONTENDS = {
    "ghdl": _add_ghdl_vhdl,
    "verific": _add_verific_vhdl,
}

FRONTENDS = sorted(_FRONTENDS.keys())

VHDL_FRONTENDS = sorted(_VHDL_FRONTENDS.keys())

DEFAULT_FRONTEND = "verilog"

def check_frontends(*, frontend, vhdl_frontend, has_verilog, has_vhdl):
    """Check that the frontends can read the design they are given.

    Args:
        frontend: str; one of `FRONTENDS`.
        vhdl_frontend: str; one of `VHDL_FRONTENDS`, or empty for none.
        has_verilog: bool; whether the design has Verilog sources.
        has_vhdl: bool; whether the design has VHDL sources.

    Returns:
        str or None; why the design cannot be read, if it cannot.
    """
    if not has_vhdl:
        return None
    if not vhdl_frontend:
        return "it has VHDL sources and no VHDL frontend to read them with"
    if not has_verilog:
        return None
    if vhdl_frontend == "ghdl":
        return "it mixes Verilog and VHDL, which the `ghdl` frontend cannot elaborate together"
    if vhdl_frontend == "verific" and frontend != "verific":
        return "it mixes Verilog and VHDL, which `verific` only elaborates together when it reads both. The Verilog frontend is `{}`".format(frontend)
    return None

def add_read_commands(*, frontend, vhdl_frontend, args, srcs, hdrs, includes, defines, vhdl_libraries, top):
    """Add the `-p` commands that read a design to `args`.

    Yosys runs each `-p` in the order given, so this goes ahead of whatever
    is to be done with the design. `check_frontends` has to have passed.

    Every Verilog frontend adds the directory of each header twice: from
    `includes`, a string that path mapping cannot rewrite, and again from the
    file, which keeps generated headers reachable when it does.

    Args:
        frontend: str; one of `FRONTENDS`.
        vhdl_frontend: str; one of `VHDL_FRONTENDS`, or empty for none.
        args: The `Args` to add to.
        srcs: depset[File]; the Verilog sources, dependencies first.
        hdrs: depset[File]; the Verilog headers.
        includes: depset[str]; the Verilog include search paths.
        defines: list[str]; `NAME` or `NAME=VALUE`.
        vhdl_libraries: list[struct(library, standard, srcs)]; the VHDL
            libraries, dependencies first.
        top: str; the top module.
    """
    verific = False
    if vhdl_libraries:
        _VHDL_FRONTENDS[vhdl_frontend](args, vhdl_libraries, top)
        verific = vhdl_frontend == "verific"
    if srcs:
        _FRONTENDS[frontend](args, srcs, hdrs, includes, defines, top)
        verific = verific or frontend == "verific"

    # Nothing `verific` analyzed is in Yosys until it is imported.
    if verific:
        args.add("-p", "verific -import " + top)
