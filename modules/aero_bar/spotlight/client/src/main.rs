mod calculator;
mod config;
mod items;

use config::{Options, options};
use json::{JsonValue, object};
use std::{
    env,
    io::{self, BufRead, BufReader, Read, Write},
    os::unix::net::UnixStream,
    path::PathBuf,
    process::ExitCode,
    time::Duration,
};

type Result<T> = std::result::Result<T, Box<dyn std::error::Error>>;

fn send(mut socket: &UnixStream, message: JsonValue) -> Result<()> {
    writeln!(socket, "{message}")?;
    Ok(())
}

fn finish(mut socket: &UnixStream, action: &str) -> Result<()> {
    send(socket, object! {"action":action})?;
    socket.set_read_timeout(Some(Duration::from_millis(500)))?;
    let _ = socket.read(&mut [0]);
    Ok(())
}

fn run(opts: Options) -> Result<ExitCode> {
    let display = env::var("WAYLAND_DISPLAY").unwrap_or_default();
    let addr = PathBuf::from(env::var("XDG_RUNTIME_DIR")?).join(format!(
        "aero-spotlight-{}",
        display.rsplit('/').next().unwrap_or("")
    ));

    let socket = match UnixStream::connect(addr) {
        Err(e)
            if opts.close
                && matches!(
                    e.kind(),
                    io::ErrorKind::NotFound | io::ErrorKind::ConnectionRefused
                ) =>
        {
            return Ok(ExitCode::SUCCESS);
        }
        result => result?,
    };

    if opts.close {
        finish(&socket, "close")?;
        return Ok(ExitCode::SUCCESS);
    }

    let config = config::read(&opts.config);
    let terminal = opts.term.as_deref().unwrap_or(&config.terminal);
    let items = items::entries(config.directories, &config.preset)?;
    let rows: Vec<_> = items
        .iter()
        .enumerate()
        .map(|(id, item)| object! {"id":id,"name":item.name.as_str(),"icon":item.icon.as_str()})
        .collect();

    send(
        &socket,
        object! {
            "action": "open",
            "images": config.preset == "image",
            "math": config.math,
            "rows": rows
        },
    )?;

    for line in BufReader::new(&socket).lines() {
        let reply = json::parse(&line?)?;
        if reply["cancel"] == true {
            return Ok(ExitCode::FAILURE);
        }

        if let Some(query) = reply["calculate"].as_str() {
            if config.math {
                send(
                    &socket,
                    object! {
                        "action": "answer",
                        "query": query,
                        "answer": calculator::answer(query)
                    },
                )?;
            }
            continue;
        }

        let item = reply["id"]
            .as_u64()
            .and_then(|id| items.get(id as usize))
            .ok_or("Invalid selection")?;

        if config.preset == "desktop-file"
            && let Err(error) = items::launch(item, terminal)
        {
            send(
                &socket,
                object! {"action":"error","message":error.to_string()},
            )?;
            continue;
        }

        if opts.write_stdout || config.write_stdout {
            println!("{}", item.path.display());
        }

        finish(&socket, "done")?;

        return Ok(ExitCode::SUCCESS);
    }

    Ok(ExitCode::FAILURE)
}

fn main() -> ExitCode {
    match options().and_then(run) {
        Ok(status) => status,
        Err(e) => {
            eprintln!("Spotlight: {e}");
            ExitCode::FAILURE
        }
    }
}
