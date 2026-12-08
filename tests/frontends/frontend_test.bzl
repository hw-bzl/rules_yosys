"""Analysis tests for the commands each frontend reads a design with."""

load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")

def _frontend_commands_test_impl(ctx):
    env = analysistest.begin(ctx)

    actions = [
        action
        for action in analysistest.target_actions(env)
        if action.mnemonic == "YosysSynth"
    ]
    asserts.equals(env, 1, len(actions))

    # Every command is the argument of a `-p`. The last one writes the
    # netlist to a path that depends on the configuration.
    argv = actions[0].argv
    commands = [argv[i + 1] for i in range(len(argv) - 1) if argv[i] == "-p"]
    asserts.equals(env, ctx.attr.commands, commands[:-1])

    return analysistest.end(env)

frontend_commands_test = analysistest.make(
    _frontend_commands_test_impl,
    doc = "Checks the Yosys commands a `yosys_netlist` target runs, up to the one that writes the netlist.",
    attrs = {
        "commands": attr.string_list(
            doc = "The expected commands, in order.",
            mandatory = True,
        ),
    },
)

def _frontend_failure_test_impl(ctx):
    env = analysistest.begin(ctx)
    asserts.expect_failure(env, ctx.attr.message)
    return analysistest.end(env)

frontend_failure_test = analysistest.make(
    _frontend_failure_test_impl,
    doc = "Checks that a `yosys_netlist` target fails analysis with a message.",
    attrs = {
        "message": attr.string(
            doc = "Text the failure has to contain.",
            mandatory = True,
        ),
    },
    expect_failure = True,
)
