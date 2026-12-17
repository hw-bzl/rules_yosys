"""Providers exposed by rules_yosys."""

load(":frontends.bzl", "DEFAULT_FRONTEND", "FRONTENDS", "VHDL_FRONTENDS")

YosysBlackboxInfo = provider(
    doc = "Modules a design can instantiate and Yosys is not to build, such as the primitives of a device. It only says what they are: `yosys_netlist` and `yosys_design` work out how the frontend of the design is told.",
    fields = {
        "libraries": "depset[VerilogInfo]; the Verilog libraries that declare the modules, dependencies first.",
        "modules": "depset[str]; the names of the modules, for the frontends that are told their blackboxes by name. Empty when they are not known.",
    },
)

YosysDesignInfo = provider(
    doc = "An elaborated design, in each format `yosys_design` was asked to write. It is not synthesized: its cells are the word-level ones of Yosys.",
    fields = {
        "blif": "File or None; the design as BLIF.",
        "json": "File or None; the design as JSON.",
        "rtlil": "File or None; the design as RTLIL.",
        "top": "str; the name of the top module.",
        "verilog": "File or None; the design as Verilog.",
    },
)

YosysNetlistInfo = provider(
    doc = "A synthesized netlist, in each format `yosys_netlist` was asked to write.",
    fields = {
        "blif": "File or None; the BLIF netlist.",
        "json": "File or None; the JSON netlist, as `nextpnr` reads it.",
        "reports": "dict[str, File]; what the reporters of `yosys_netlist` wrote, by name.",
        "rtlil": "File or None; the RTLIL netlist.",
        "top": "str; the name of the top module.",
        "verilog": "File or None; the Verilog netlist.",
    },
)

def _yosys_toolchain_info_init(
        *,
        yosys,
        args = [],
        data = None,
        env = {},
        frontend = DEFAULT_FRONTEND,
        plugins = None,
        vhdl_frontend = ""):
    """The constructor of `YosysToolchainInfo`.

    Only `yosys` has to be given, so a rule that builds the provider itself
    keeps working when a field is added.

    Args:
        yosys: FilesToRunProvider; the `yosys` executable.
        args: list[str]; extra `yosys` flags. Defaults to none.
        data: depset[File]; what `yosys` reads from next to itself. Defaults
            to nothing.
        env: dict[str, str]; extra environment variables. Defaults to none.
        frontend: str; one of `FRONTENDS`. Defaults to `verilog`.
        plugins: depset[File]; plugins to load. Defaults to none.
        vhdl_frontend: str; one of `VHDL_FRONTENDS`, or empty for none, the
            default.

    Returns:
        dict; the value of each field.
    """
    if frontend not in FRONTENDS:
        fail("YosysToolchainInfo: unknown `frontend` `{}`, expected one of {}.".format(frontend, FRONTENDS))
    if vhdl_frontend and vhdl_frontend not in VHDL_FRONTENDS:
        fail("YosysToolchainInfo: unknown `vhdl_frontend` `{}`, expected one of {}.".format(vhdl_frontend, VHDL_FRONTENDS))
    return {
        "args": args,
        "data": data if data != None else depset(),
        "env": env,
        "frontend": frontend,
        "plugins": plugins if plugins != None else depset(),
        "vhdl_frontend": vhdl_frontend,
        "yosys": yosys,
    }

YosysToolchainInfo, _new_yosys_toolchain_info = provider(
    doc = "A Yosys toolchain: the `yosys` executable and how to run it. Rules find it as the `yosys` of the toolchain they resolve for `@rules_yosys//yosys:toolchain_type`. Only `yosys` has to be given to build one.",
    fields = {
        "args": "list[str]; extra `yosys` flags, ahead of the ones a rule adds.",
        "data": "depset[File]; what `yosys` reads from next to itself: the `share` directory and `yosys-abc`. They have to be inputs of the action, so that they are staged where `yosys` looks.",
        "env": "dict[str, str]; extra environment variables for actions.",
        "frontend": "str; the frontend rules read Verilog sources with unless they name one.",
        "plugins": "depset[File]; plugins to load with `-m`. They have to be inputs of the action.",
        "vhdl_frontend": "str; the frontend rules read VHDL sources with unless they name one. Empty when the toolchain cannot read VHDL.",
        "yosys": "FilesToRunProvider; the `yosys` executable. Pass it as `executable` of `ctx.actions.run` so its runfiles (`yosys-abc`, the `share` directory) are staged with it.",
    },
    init = _yosys_toolchain_info_init,
)
