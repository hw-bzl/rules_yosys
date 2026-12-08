"""# rules_yosys settings"""

load("@bazel_skylib//rules:common_settings.bzl", "bool_flag")

visibility(["private"])

def log(name = "log"):
    """Declare the flag that keeps the Yosys log.

    When enabled, `yosys_netlist` also writes the Yosys log to `<name>.log` and
    offers it in the `log` output group:

    ```
    bazel build //:counter_netlist \\
        --@rules_yosys//yosys/settings:log \\
        --output_groups=+log
    ```

    Off by default because the log is not the same from one run to the next.
    The footer with the time and memory of the run is left out, but ABC
    reports the time it took in the middle of it. That makes it a poor output
    to cache or to depend on; `reports` of `yosys_netlist` is the way to keep
    what in it does not change.

    Args:
        name (str): name of the generated `bool_flag`.
    """
    bool_flag(
        name = name,
        build_setting_default = False,
    )
