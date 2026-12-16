# Rules

Three public rules, both re-exported from `//yosys:defs.bzl`.

| Rule | Produces | Consumes |
|---|---|---|
| `yosys_netlist` | netlists and `YosysNetlistInfo` | a `verilog_library` or `vhdl_library` |
| `yosys_design` | the elaborated design and `YosysDesignInfo` | a `verilog_library` or `vhdl_library` |
| `yosys_toolchain` | `YosysToolchainInfo` | the `yosys` executable |

- [`yosys_netlist`](./yosys_netlist.md) writes the netlist as any of JSON, Verilog, RTLIL and BLIF.
- [`yosys_design`](./yosys_design.md) writes the design as it is before synthesis, in the same formats. It is for checks that compare what the sources say with what synthesis made of it.
- [`yosys_toolchain`](./yosys_toolchain.md) binds the `yosys` executable, with any extra flags and plugins, to the toolchain type the other two resolve.
- [Providers](./yosys_info.md) describes `YosysNetlistInfo`, which rules that take a netlist (place and route, for one) read, and `YosysDesignInfo`.

Both actions support path mapping (`--experimental_output_paths=strip`), unless the design has defines, on its libraries or on the target. The value of a define can name a file, and it is a string that path mapping cannot rewrite.

Yosys is held to one thread unless a target sets `threads`, and the action reserves as many cores as it is given threads. Whether its warnings are printed is up to the `args` of the [toolchain](./toolchains.md): the one rules_yosys registers keeps them out.

Besides the netlists, `yosys_netlist` writes the `reports` it is given reporters for. A reporter is an executable of yours that runs once Yosys is done, reads the log and the netlists, and writes one file. The reports are on `YosysNetlistInfo` for rules that want to read them. The Yosys log is not: it carries the time ABC took, so it is only written under a [setting](./settings.md).

## Defines

A `verilog_library` carries its own `defines`. They apply to the whole design, since a macro given to Yosys is defined for every file it reads, so it is an error for two libraries to give one name two values. The `defines` of `yosys_netlist` and `yosys_design` are for values chosen per target, and override the ones of the libraries.

## Blackboxes

A design can instantiate modules it is not to build, such as the primitives of a device. [`yosys_blackbox`](./yosys_blackbox.md) names the `verilog_library` targets that declare them, and the `blackboxes` of `yosys_netlist` and `yosys_design` take it. Yosys keeps the ports and parameters of each module and drops what is inside, so their instances stay in what it writes.

The libraries are ordinary ones. A design lists them in `deps` for the tools that read the models in them, and a file that is under both `module` and `blackboxes` is read once, as a blackbox.

How the blackboxes are read depends on the `frontend`:

| `frontend` | Commands |
|---|---|
| `verilog` | one `read_verilog -lib` per file, ahead of the design |
| `slang` | the files on the `read_slang` of the design, with a `--blackboxed-module` for each of `modules` |
| `verific`, `systemverilog` | an error |

`slang` only leaves out the modules it is given the name of, so `modules` has to have every one the design instantiates. A name the sources do not declare fails the build: `yosys_blackbox` has a validation action that reads them with `read_verilog` and looks for each one. It cannot tell that a name is missing from `modules`.

`yosys_blackbox` returns `YosysBlackboxInfo`, which a rule of yours can return as well, with the names worked out however suits it.

## Frontends

A frontend is the Yosys command that reads the sources. Verilog and VHDL each have their own: `frontend` and `vhdl_frontend`. `yosys_netlist` and `yosys_design` take each from their attribute of that name, or from the toolchain when that is empty.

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
