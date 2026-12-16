# Custom toolchains

rules_yosys registers a toolchain of its own, so most users never declare one. Declare your own to synthesize with another build of Yosys, for example a newer release or one with plugins.

The interface is the `yosys` executable. `yosys_netlist` calls it with `-q` and a list of `-p <command>`. Bind anything that takes those to a [`yosys_toolchain`](./yosys_toolchain.md) and register it from the root module, where it takes precedence over the one rules_yosys registers.

A toolchain registered by the root module comes ahead of every other one, whatever the order of its `bazel_dep` lines. A rule set that ships its own Yosys should tell its consumers to register that toolchain from their root module.

## Files `yosys` reads

Yosys reads its `share` directory and `yosys-abc` from next to itself, and writes the path of every `share` file it reads into the netlist. The runfiles of the `yosys` executable are inputs of every action, so they are staged where `yosys` is.

Where "next to itself" is depends on the build of Yosys. The stock one asks the operating system (`/proc/self/exe` on Linux), which answers with an absolute path on the machine that runs the build, and that path lands in the netlist. The `yosys` module of the Bazel Central Registry is built to use the path it was invoked with, and to write a file of the `share` directory as `+/<path>`, so its netlists do not name where the build ran. A toolchain with another build of Yosys is responsible for the same.

The sources of a design are written as Bazel passes them. A generated source is under `bazel-out/<configuration>/`, so a netlist that names one still changes with the configuration unless the build uses `--experimental_output_paths=strip`.

## Flags and plugins

`args` are extra `yosys` flags for every run, placed ahead of the ones a rule adds. `plugins` are files loaded with `-m`, such as a frontend or a pass built as a shared library. A plugin has to be built against the same Yosys as the toolchain's `yosys`.

`args` is also where a toolchain decides what a build prints. `yosys_netlist` and `yosys_design` pass `-q`, which leaves warnings and errors. The toolchain rules_yosys registers adds `-w '.*'`, so that a warning is not printed either. To see them, register a toolchain without it:

```python
yosys_toolchain(
    name = "yosys_toolchain_def",
    yosys = "@yosys",
)
```

`frontend` and `vhdl_frontend` are the [frontends](./rules.md#frontends) every target reads its Verilog and VHDL sources with unless it names one. A toolchain with no `vhdl_frontend` cannot read VHDL. A toolchain that loads the slang plugin and uses it by default:

```python
yosys_toolchain(
    name = "yosys_toolchain_def",
    frontend = "slang",
    plugins = ["@yosys-slang//src/yosys_plugin:slang.so"],
    yosys = "@yosys",
)
```

## Example: a Yosys installed on the host

A wrapper that resolves `yosys` from `PATH`, for when the actions already run somewhere it is installed (the [OSS CAD Suite](https://github.com/YosysHQ/oss-cad-suite-build) in a container image, for one). It is not hermetic: Bazel does not know when that `yosys` changes.

```sh
#!/bin/sh
# yosys.sh
exec yosys "$@"
```

```python
# BUILD.bazel
load("@rules_shell//shell:sh_binary.bzl", "sh_binary")
load("@rules_yosys//yosys:yosys_toolchain.bzl", "yosys_toolchain")

sh_binary(
    name = "yosys",
    srcs = ["yosys.sh"],
)

yosys_toolchain(
    name = "yosys_toolchain_def",
    yosys = ":yosys",
)

toolchain(
    name = "yosys_toolchain",
    toolchain = ":yosys_toolchain_def",
    toolchain_type = "@rules_yosys//yosys:toolchain_type",
)
```

```python
# MODULE.bazel
register_toolchains("//:yosys_toolchain")
```

Actions do not inherit the `PATH` Bazel was started with. If `yosys` is not where the default one looks, name its absolute path in the wrapper or set `env = {"PATH": "..."}` on the toolchain.
