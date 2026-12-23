# Good practice on a shared server

If you have an account on a server you share with others, and were pointed to this page, these rules apply to you.
"The admin" below is the person who gave you your account.
A machine with rules of its own adds them in its own page.
For the GB10 machine, that page is `docs/gpu-server/README.md` in this repository.
On the machine, both pages are in `/usr/local/share/doc/gpu-server/`.

## Before you start

- Check who else is working and what is running:

  ```console
  who
  htop
  ```

- Start long jobs inside `tmux` or `screen`, so they survive a dropped connection.
  Reattach with `tmux attach` or `screen -r`.
  On an account that several people log into, name your session instead, as `docs/shared-server.md` shows: otherwise you attach to someone else's.

## Installing software

Do not install software on the server, not even in your own home (for example into `~/.local/bin`).
Ask the admin, who installs it for everyone.
Coding agents such as Claude Code and Codex are never allowed on a server, whether in your home, system-wide or in a container.
The exceptions are:

- the Python packages of your projects, and the Python versions they need, through `uv` (below);
- the VS Code server (below);
- anything inside your own containers.

## Python: use `uv`

Use `uv` instead of `pip install --user`, `conda` or a system-wide `pip`, so each project has its own environment and nothing leaks into the system.
If `command -v uv` finds nothing, ask the admin to install it.

```console
uv init myproject
cd myproject
uv add numpy
uv run python script.py
```

For an existing project with a `pyproject.toml`:

```console
uv sync
```

`uv` downloads a Python version on its own when a project needs one.
To run a command-line tool once, use `uvx`, for example `uvx ruff check`.

Do not run `uv tool install` or `uv python install`: both put commands into `~/.local/bin`.
Ask the admin instead.
On an account that several people log into, only the admin runs them.

The cache of `uv` lives in `~/.cache/uv` and grows over time.
Clear it now and then:

```console
uv cache prune
```

## VS Code Remote-SSH

Allowed.
VS Code installs its server into `~/.vscode-server` on first connect.

- Install only the extensions you use on the server: each one runs there and takes memory.
- Keep VS Code from watching and indexing large folders, such as data or model weights.
  In the remote settings:

  ```json
  "files.watcherExclude": { "**/data/**": true, "**/models/**": true },
  "search.exclude": { "**/data/**": true, "**/models/**": true }
  ```

- Close the remote window when you are done, so its server and extensions stop running.
- Run long jobs in `tmux` or `screen`, not only in the VS Code terminal: a job there may not survive a lost connection.

## Docker

- Never `sudo docker`.
  If `docker` says "permission denied", ask the admin to add you to the `docker` group, then log in again.
- Use Compose, with your name on the project, so your containers do not collide with someone else's that use the same folder name:

  ```console
  docker compose -p "$USER-myservice" up -d
  docker compose -p "$USER-myservice" down
  ```

  Without `-p`, `down` acts on the project named after the folder, which may be someone else's.
  On an account that several people log into, `$USER` is the same for everyone: write your own name instead.
- Publish ports on `127.0.0.1` only, for example `127.0.0.1:8080:80`.
  A port published without it is open to the whole network.
  Docker's published ports also bypass the firewall.
  Reach it from your laptop through an SSH tunnel:

  ```console
  ssh -L 8080:127.0.0.1:8080 <server>
  ```

- Touch only your own containers, images and volumes.
  Never run a `prune` command (`docker system prune`, `docker image prune`, `docker volume prune` and the like): they delete what is not in use right now, including other people's stopped containers, images and volumes.
  Remove your own by name with `docker rm`, `docker rmi` and `docker volume rm`.
- See who started which container (Compose records the folder each project was started from):

  ```console
  docker ps --format '{{.Names}}  {{.Label "com.docker.compose.project.working_dir"}}'
  ```

## Disk

The disk is shared.
Check your use, and delete what you no longer need:

```console
du -sh ~
docker system df
```

## Secrets

- Never put tokens, keys or passwords in a shared folder, a container image or a file under version control.
- Keep a token file readable only by you:

  ```console
  chmod 600 <file>
  ```

- Do not export tokens in `~/.bashrc` on a shared account: everyone on it can read them.

## Problems

Ask the admin before you do anything that needs `sudo`.
