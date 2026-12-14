use crate::Result;
use lexopt::prelude::*;
use std::{
    env, fs,
    path::{Path, PathBuf},
};

pub struct Options {
    pub config: PathBuf,
    pub term: Option<String>,
    pub close: bool,
    pub write_stdout: bool,
}

pub fn options() -> Result<Options> {
    let mut opts = Options {
        config: "~/jotto-utils/spotlight/app.conf".into(),
        term: None,
        close: false,
        write_stdout: false,
    };
    let mut parser = lexopt::Parser::from_env();
    while let Some(arg) = parser.next()? {
        match arg {
            Long("config") => opts.config = parser.value()?.into(),
            Long("term") => opts.term = Some(parser.value()?.string()?),
            Long("close") => opts.close = true,
            Long("write-stdout") => opts.write_stdout = true,
            Short('h') | Long("help") => {
                println!(
                    "Usage: spotlight [--config FILE] [--term COMMAND] [--close] [--write-stdout]"
                );
                std::process::exit(0);
            }
            _ => return Err(arg.unexpected().into()),
        }
    }
    Ok(opts)
}

fn expand(path: &Path) -> PathBuf {
    if let Ok(rest) = path.strip_prefix("~")
        && let Some(home) = env::var_os("HOME")
    {
        return PathBuf::from(home).join(rest);
    }
    path.to_owned()
}

#[derive(Default)]
pub struct Config {
    pub directories: Vec<PathBuf>,
    pub preset: String,
    pub math: bool,
    pub terminal: String,
    pub write_stdout: bool,
}

pub fn read(path: &Path) -> Config {
    let mut config = Config::default();
    let contents = fs::read_to_string(expand(path)).unwrap_or_default();
    let mut in_dirs = false;
    for line in contents.lines() {
        match line {
            "[dir start]" => in_dirs = true,
            "[dir end]" => in_dirs = false,
            "" => continue,
            _ if in_dirs => config.directories.push(expand(Path::new(line))),
            _ => match line.split_once('=') {
                Some(("render_preset", value)) => config.preset = value.into(),
                Some(("term", value)) => config.terminal = value.into(),
                Some(("math_enabled", value)) => config.math = value == "true",
                Some(("write_stdout", value)) => config.write_stdout = value == "true",
                _ => (),
            },
        }
    }
    config
}
