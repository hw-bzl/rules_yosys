"""Providers exposed by rules_yosys."""

YosysNetlistInfo = provider(
    doc = "A synthesized netlist, in each format `yosys_synth` was asked to write.",
    fields = {
        "blif": "File or None; the BLIF netlist.",
        "json": "File or None; the JSON netlist, as `nextpnr` reads it.",
        "reports": "dict[str, File]; what the reporters of `yosys_synth` wrote, by name.",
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
