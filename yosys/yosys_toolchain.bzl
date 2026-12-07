"""Public entry point for `yosys_toolchain`."""

load("//yosys/private:yosys_toolchain.bzl", _yosys_toolchain = "yosys_toolchain")

yosys_toolchain = _yosys_toolchain
