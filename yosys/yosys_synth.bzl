"""Public entry point for `yosys_synth`."""

load("//yosys/private:yosys_synth.bzl", _yosys_synth = "yosys_synth")

yosys_synth = _yosys_synth
