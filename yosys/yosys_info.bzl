"""Public entry point for the rules_yosys providers."""

load(
    "//yosys/private:providers.bzl",
    _YosysBlackboxInfo = "YosysBlackboxInfo",
    _YosysDesignInfo = "YosysDesignInfo",
    _YosysNetlistInfo = "YosysNetlistInfo",
    _YosysToolchainInfo = "YosysToolchainInfo",
)

YosysBlackboxInfo = _YosysBlackboxInfo
YosysDesignInfo = _YosysDesignInfo
YosysNetlistInfo = _YosysNetlistInfo
YosysToolchainInfo = _YosysToolchainInfo
