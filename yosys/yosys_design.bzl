"""Public entry point for `yosys_design`."""

load("//yosys/private:yosys_design.bzl", _yosys_design = "yosys_design")

yosys_design = _yosys_design
