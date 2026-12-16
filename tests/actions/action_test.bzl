"""Analysis tests for how the rules run Yosys."""

load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")

_MNEMONICS = ["YosysElaborate", "YosysSynth"]

def _action_test_impl(ctx):
    env = analysistest.begin(ctx)

    actions = [
        action
        for action in analysistest.target_actions(env)
        if action.mnemonic in _MNEMONICS
    ]
    asserts.equals(env, 1, len(actions))
    action = actions[0]

    asserts.equals(env, ctx.attr.threads, action.env.get("YOSYS_MAX_THREADS"))

    # `-w .*` is how a toolchain tells Yosys to keep its warnings to itself.
    argv = action.argv
    quiet = [argv[i + 1] for i in range(len(argv) - 1) if argv[i] == "-w"]
    asserts.equals(env, [] if ctx.attr.warnings else [".*"], quiet)

    # Every command is the argument of a `-p`.
    prefix = "verilog_defaults -add -D"
    defines = [
        argv[i + 1][len(prefix):]
        for i in range(len(argv) - 1)
        if argv[i] == "-p" and argv[i + 1].startswith(prefix)
    ]
    asserts.equals(env, ctx.attr.defines, defines)

    return analysistest.end(env)

_ATTRS = {
    "defines": attr.string_list(
        doc = "The expected defines of the action, in order.",
    ),
    "threads": attr.string(
        doc = "The expected `YOSYS_MAX_THREADS` of the action.",
        default = "1",
    ),
    "warnings": attr.bool(
        doc = "Whether the toolchain is expected to have Yosys print warnings.",
        default = True,
    ),
}

action_test = analysistest.make(
    _action_test_impl,
    doc = "Checks the threads and the warnings of the Yosys action of a target.",
    attrs = _ATTRS,
)

bcr_toolchain_action_test = analysistest.make(
    _action_test_impl,
    doc = "The same as `action_test`, with the toolchain rules_yosys registers for its users.",
    attrs = _ATTRS,
    config_settings = {
        "//command_line_option:extra_toolchains": [str(Label("//yosys/toolchains:yosys_bcr_toolchain"))],
    },
)
