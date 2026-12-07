//! Runs Yosys, then the reporters that turn what the run left behind into
//! reports.
//!
//! The Yosys log is not the same from one run to the next, so it is a poor
//! output for an action. A reporter gets to read it here, inside the action
//! that wrote it, and only what the reporter writes is kept.
//!
//! ```text
//! process_wrapper [--log <path>] [--env=<NAME>=<VALUE>]...
//!                 [--reporter <executable> <output>]...
//!                 -- <yosys> [<yosys argument>]...
//! ```
//!
//! - `--log`: keep the log at this path. Without it the log is removed once
//!   the reporters are done.
//! - `--env`: an environment variable for the reporters.
//! - `--reporter`: an executable to run once Yosys succeeded, and the one
//!   file it has to write.
//!
//! A reporter is run without arguments. On top of the `--env` variables it
//! gets `YOSYS_LOG`, the log to read, and `YOSYS_REPORT`, the file to write.

use std::env;
use std::ffi::OsString;
use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, ExitCode};

struct Reporter {
    executable: PathBuf,
    output: PathBuf,
}

struct Options {
    log: Option<PathBuf>,
    env: Vec<(String, String)>,
    reporters: Vec<Reporter>,
    yosys: Vec<OsString>,
}

fn parse_args(args: impl Iterator<Item = OsString>) -> Result<Options, String> {
    let mut options = Options {
        log: None,
        env: Vec::new(),
        reporters: Vec::new(),
        yosys: Vec::new(),
    };

    let mut args = args;
    let value = |flag: &str, args: &mut dyn Iterator<Item = OsString>| {
        args.next()
            .ok_or_else(|| format!("{flag} is missing a value"))
    };

    while let Some(arg) = args.next() {
        let text = arg.to_string_lossy().into_owned();
        if text == "--" {
            options.yosys = args.collect();
            break;
        } else if text == "--log" {
            options.log = Some(PathBuf::from(value("--log", &mut args)?));
        } else if text == "--reporter" {
            let executable = PathBuf::from(value("--reporter", &mut args)?);
            let output = PathBuf::from(value("--reporter", &mut args)?);
            options.reporters.push(Reporter { executable, output });
        } else if let Some(assignment) = text.strip_prefix("--env=") {
            let (name, value) = assignment
                .split_once('=')
                .ok_or_else(|| format!("--env needs NAME=VALUE, got `{assignment}`"))?;
            options.env.push((name.to_owned(), value.to_owned()));
        } else {
            return Err(format!("unknown argument `{text}`"));
        }
    }

    if options.yosys.is_empty() {
        return Err("no Yosys command line after `--`".to_owned());
    }
    Ok(options)
}

/// Where the log goes: where it is to be kept, or next to the first report
/// until the reporters are done with it.
fn log_path(options: &Options) -> Result<PathBuf, String> {
    if let Some(log) = &options.log {
        return Ok(log.clone());
    }
    let first = options
        .reporters
        .first()
        .ok_or("nothing to do: neither --log nor --reporter was given")?;
    let mut name = first.output.clone().into_os_string();
    name.push(".yosys.log");
    Ok(PathBuf::from(name))
}

/// A path the kernel will not look up in `PATH`. `Command` does that for
/// a program without a `/`, which a path given by Bazel may be.
fn program(path: &Path) -> PathBuf {
    if path.components().count() > 1 {
        path.to_path_buf()
    } else {
        Path::new(".").join(path)
    }
}

fn run(options: &Options, log: &Path) -> Result<Option<u8>, String> {
    let yosys = PathBuf::from(&options.yosys[0]);
    let status = Command::new(program(&yosys))
        .arg("-l")
        .arg(log)
        .args(&options.yosys[1..])
        .status()
        .map_err(|error| format!("could not run {}: {error}", yosys.display()))?;
    if !status.success() {
        // Yosys has said why. Pass its exit code on.
        return Ok(Some(status.code().map_or(1, |code| code as u8)));
    }

    for reporter in &options.reporters {
        let status = Command::new(program(&reporter.executable))
            .envs(options.env.iter().map(|(name, value)| (name, value)))
            .env("YOSYS_LOG", log)
            .env("YOSYS_REPORT", &reporter.output)
            .status()
            .map_err(|error| {
                format!("could not run {}: {error}", reporter.executable.display())
            })?;
        if !status.success() {
            return Err(format!(
                "the reporter {} failed: {status}",
                reporter.executable.display()
            ));
        }
        if !reporter.output.is_file() {
            return Err(format!(
                "the reporter {} did not write {} (YOSYS_REPORT)",
                reporter.executable.display(),
                reporter.output.display()
            ));
        }
    }
    Ok(None)
}

fn main() -> ExitCode {
    let options = match parse_args(env::args_os().skip(1)) {
        Ok(options) => options,
        Err(error) => {
            eprintln!("process_wrapper: {error}");
            return ExitCode::from(2);
        }
    };
    let log = match log_path(&options) {
        Ok(log) => log,
        Err(error) => {
            eprintln!("process_wrapper: {error}");
            return ExitCode::from(2);
        }
    };

    let result = run(&options, &log);

    // The log is only an output when it was asked for.
    if options.log.is_none() {
        if let Err(error) = fs::remove_file(&log) {
            if error.kind() != std::io::ErrorKind::NotFound {
                eprintln!("process_wrapper: could not remove {}: {error}", log.display());
                return ExitCode::FAILURE;
            }
        }
    }

    match result {
        Ok(None) => ExitCode::SUCCESS,
        Ok(Some(code)) => ExitCode::from(code),
        Err(error) => {
            eprintln!("process_wrapper: {error}");
            ExitCode::FAILURE
        }
    }
}
