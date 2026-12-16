"""Providers exposed by rules_yosys."""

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

YosysToolchainInfo = provider(
    doc = "A Yosys toolchain: the `yosys` executable and how to run it.",
    fields = {
        "args": "list[str]; extra `yosys` flags, ahead of the ones a rule adds.",
        "data": "depset[File]; what `yosys` reads from next to itself: the `share` directory and `yosys-abc`. They have to be inputs of the action, so that they are staged where `yosys` looks.",
        "env": "dict[str, str]; extra environment variables for actions.",
        "frontend": "str; the frontend rules read Verilog sources with unless they name one.",
        "plugins": "depset[File]; plugins to load with `-m`. They have to be inputs of the action.",
        "vhdl_frontend": "str; the frontend rules read VHDL sources with unless they name one. Empty when the toolchain cannot read VHDL.",
        "yosys": "FilesToRunProvider; the `yosys` executable. Pass it as `executable` of `ctx.actions.run` so its runfiles (`yosys-abc`, the `share` directory) are staged with it.",
    },
)
