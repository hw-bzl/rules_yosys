"""Public entry point for `yosys_blackbox`."""

load("//yosys/private:yosys_blackbox.bzl", _yosys_blackbox = "yosys_blackbox")

yosys_blackbox = _yosys_blackbox
