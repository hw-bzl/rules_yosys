// A Yosys plugin for the tests: `synth_plugin` runs `synth` with the
// arguments it is given, so a netlist from it proves the plugin was loaded.

#include "kernel/yosys.h"

USING_YOSYS_NAMESPACE
PRIVATE_NAMESPACE_BEGIN

struct SynthPluginPass : public Pass {
    SynthPluginPass() : Pass("synth_plugin", "run synth from a plugin") {}

    void execute(std::vector<std::string> args, RTLIL::Design *design) override {
        std::string command = "synth";
        for (size_t i = 1; i < args.size(); i++) {
            command += " " + args[i];
        }
        Pass::call(design, command);
    }
} SynthPluginPass;

PRIVATE_NAMESPACE_END
