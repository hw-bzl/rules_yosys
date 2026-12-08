"""Public entry point for the rules_yosys providers."""

load(
    "//yosys/private:providers.bzl",
    _YosysDesignInfo = "YosysDesignInfo",
    _YosysNetlistInfo = "YosysNetlistInfo",
    _YosysToolchainInfo = "YosysToolchainInfo",
)

YosysDesignInfo = _YosysDesignInfo
YosysNetlistInfo = _YosysNetlistInfo
YosysToolchainInfo = _YosysToolchainInfo
