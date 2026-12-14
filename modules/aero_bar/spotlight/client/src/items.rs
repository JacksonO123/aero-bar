use crate::Result;
use percent_encoding::{NON_ALPHANUMERIC, percent_encode};
use std::{
    collections::{BTreeMap, HashMap},
    env, fs, io,
    os::unix::{ffi::OsStrExt, process::CommandExt},
    path::PathBuf,
    process::{Command, Stdio},
};

pub struct Item {
    pub name: String,
    pub icon: String,
    pub path: PathBuf,
    command: String,
    terminal: bool,
}

fn desktop(path: PathBuf) -> Option<Item> {
    if !path.is_file() {
        return None;
    }
    let contents = fs::read_to_string(&path).ok()?;
    let mut fields = HashMap::new();
    let mut active = false;
    for line in contents.lines().map(str::trim) {
        if line.starts_with('[') {
            active = line == "[Desktop Entry]";
        } else if active && let Some((key, value)) = line.split_once('=') {
            fields.entry(key.trim()).or_insert(value.trim());
        }
    }
    let field = |key| fields.get(key).copied().unwrap_or("");
    if !field("Type").eq_ignore_ascii_case("application")
        || field("Name").is_empty()
        || ["Hidden", "NoDisplay"]
            .iter()
            .any(|key| field(key).eq_ignore_ascii_case("true"))
    {
        return None;
    }
    Some(Item {
        name: field("Name").into(),
        icon: field("Icon").into(),
        path,
        command: field("Exec").into(),
        terminal: field("Terminal") == "true",
    })
}

fn image(path: PathBuf) -> Result<Item> {
    let absolute = std::path::absolute(&path)?;
    const PATH_ENCODE_SET: percent_encoding::AsciiSet = NON_ALPHANUMERIC
        .remove(b'/')
        .remove(b'.')
        .remove(b'-')
        .remove(b'_')
        .remove(b'~');
    let icon = format!(
        "file://{}",
        percent_encode(absolute.as_os_str().as_bytes(), &PATH_ENCODE_SET)
    );
    Ok(Item {
        name: path
            .file_name()
            .unwrap_or_default()
            .to_string_lossy()
            .into_owned(),
        icon,
        path,
        command: String::new(),
        terminal: false,
    })
}

pub fn entries(dirs: Vec<PathBuf>, preset: &str) -> Result<Vec<Item>> {
    let pattern = match preset {
        "image" => "",
        "desktop-file" => ".desktop",
        _ => return Ok(Vec::new()),
    };
    let search = env::current_exe()?.with_file_name("dir-search");
    let output = Command::new(search)
        .arg("--null")
        .arg(pattern)
        .args(dirs)
        .output()?;
    if !output.status.success() {
        return Err("Directory search failed".into());
    }
    let paths = output
        .stdout
        .split(|&byte| byte == 0)
        .filter(|bytes| !bytes.is_empty())
        .map(|bytes| PathBuf::from(std::ffi::OsStr::from_bytes(bytes)));
    if preset == "image" {
        return paths.map(image).collect();
    }

    // Keep the first entry for each name, in alphabetical order.
    let mut applications = BTreeMap::new();
    for item in paths.filter_map(desktop) {
        applications.entry(item.name.to_lowercase()).or_insert(item);
    }
    Ok(applications.into_values().collect())
}

pub fn launch(item: &Item, term: &str) -> Result<()> {
    let mut args =
        shlex::split(if item.terminal { term } else { "" }).ok_or("Invalid terminal command")?;
    let command: Vec<_> = shlex::split(&item.command)
        .ok_or("Invalid desktop command")?
        .into_iter()
        .filter_map(|arg| match arg.as_str() {
            "%%" => Some("%".into()),
            s if s.starts_with('%') => None,
            _ => Some(arg),
        })
        .collect();
    if command.is_empty() {
        return Err("Desktop entry has no executable".into());
    }
    args.extend(command);
    let mut process = Command::new(&args[0]);
    process
        .args(&args[1..])
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null());

    // Start the application in its own session. setsid is safe to call after fork.
    unsafe {
        process.pre_exec(|| {
            if libc::setsid() < 0 {
                Err(io::Error::last_os_error())
            } else {
                Ok(())
            }
        });
    }
    process.spawn()?;
    Ok(())
}
