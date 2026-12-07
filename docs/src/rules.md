# Rules

Two public rules, both re-exported from `//yosys:defs.bzl`.

| Rule | Produces | Consumes |
|---|---|---|
| `yosys_synth` | netlists and `YosysNetlistInfo` | a `verilog_library` or `vhdl_library` |
| `yosys_toolchain` | `YosysToolchainInfo` | the `yosys` executable |

- [`yosys_synth`](./yosys_synth.md) writes the netlist as any of JSON, Verilog, RTLIL and BLIF.
- [`yosys_toolchain`](./yosys_toolchain.md) binds the `yosys` executable, with any extra flags and plugins, to the toolchain type `yosys_synth` resolves.
- [Providers](./yosys_info.md) describes `YosysNetlistInfo`, which rules that take a netlist (place and route, for one) read.

The synthesis action supports path mapping (`--experimental_output_paths=strip`).

Besides the netlists, `yosys_synth` writes the `reports` it is given reporters for. A reporter is an executable of yours that runs once Yosys is done, reads the log and the netlists, and writes one file. The reports are on `YosysNetlistInfo` for rules that want to read them. The Yosys log is not: it carries the time ABC took, so it is only written under a [setting](./settings.md).

## Frontends

A frontend is the Yosys command that reads the sources. Verilog and VHDL each have their own: `frontend` and `vhdl_frontend`. `yosys_synth` takes each from its attribute of that name, or from the toolchain when that is empty.

| `frontend` | Commands | Where it comes from |
|---|---|---|
| `verilog` (default) | `verilog_defaults`, one `read_verilog` per file | built into Yosys |
| `slang` | `slang_defaults`, one `read_slang` for the design | upstream Yosys when built with slang, or the `yosys-slang` plugin |
| `verific` | `verific -vlog-define`, `-vlog-incdir`, one `verific -sv` or `-vlog2k` per file, `verific -import` | Tabby CAD builds of Yosys |
| `systemverilog` | `systemverilog_defaults`, one `read_systemverilog` for the design | the Synlig plugin |

| `vhdl_frontend` | Commands | Where it comes from |
|---|---|---|
| none (default) | a design with VHDL is an error | |
| `ghdl` | one `ghdl --std=.. --work=<library> <files>.. -e <top>` | the ghdl-yosys-plugin |
| `verific` | one `verific -work <library> -vhdl..` per file, `verific -import` | Tabby CAD builds of Yosys |

rules_yosys only spells the commands. The `yosys` of the toolchain has to have the frontend, compiled in or loaded through `plugins`. The one registered by default only has `verilog`, and it is the only one the tests of rules_yosys run. The others are checked by the commands they generate.

## VHDL

`module` can be a `vhdl_library`, and a `verilog_library` can reach VHDL through `vhdl_deps`. Either way the VHDL needs a `vhdl_frontend`. What is given is checked against it during analysis:

- VHDL with no `vhdl_frontend` on the target or the toolchain is an error.
- `ghdl` reads designs that are VHDL only. One that mixes Verilog and VHDL is an error.
- `verific` reads a mixed design when `frontend` is `verific` as well. Any other `frontend` with it is an error.
