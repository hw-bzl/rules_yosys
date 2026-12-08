"""Public entry point for `yosys_netlist`."""

load("//yosys/private:yosys_netlist.bzl", _yosys_netlist = "yosys_netlist")

yosys_netlist = _yosys_netlist
