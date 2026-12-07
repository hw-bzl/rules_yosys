"""Public entry point for the rules_yosys providers."""

load(
    "//yosys/private:providers.bzl",
    _YosysNetlistInfo = "YosysNetlistInfo",
    _YosysToolchainInfo = "YosysToolchainInfo",
)

YosysNetlistInfo = _YosysNetlistInfo
YosysToolchainInfo = _YosysToolchainInfo
