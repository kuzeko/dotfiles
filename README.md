# dotfiles

[![make test](https://github.com/kuzeko/dotfiles/actions/workflows/make-test.yml/badge.svg)](https://github.com/kuzeko/dotfiles/actions/workflows/make-test.yml)

Personal shell, git and terminal configuration for macOS, Ubuntu and Debian, linked into the home folder with `make`.
It also holds the rules for the shared servers that its owner looks after.

- [Were you given an account on a shared server?](#were-you-given-an-account-on-a-shared-server)
- [Install](#install)
- [Customize](#customize)
- [Per-machine additions](#per-machine-additions)
- [Missing applications](#missing-applications)
- [SSH Keygen](#ssh-keygen)
- [Here be Dragons](#here-be-dragons)
- [Other configurations](#other-configurations)
- [Tests](#tests)

## Were you given an account on a shared server?

If you were sent here because you have an account on a server you share with others, read these first.
Reading them is all you need to do: you do not need to clone or install this repository.

- [docs/server-good-practice.md](docs/server-good-practice.md): the rules on every such server: what you may install, Python with `uv`, VS Code, Docker, disk and secrets.
- [docs/gpu-server/README.md](docs/gpu-server/README.md): if your server is the GPU machine (NVIDIA GB10), also these.
  Its CPU and GPU share one memory with no limit, so check the load before a large job.

If several people log into one shared account, such as `ubuntu`, also read [docs/shared-server.md](docs/shared-server.md).
It explains how to work on that account without stepping on each other.

## Install

This section is for you if you want these dotfiles on your own account.
Clone the repository and switch to a local branch for your own edits:

```console
git clone https://github.com/kuzeko/dotfiles.git
cd dotfiles
git checkout -b local
```

Then run the command for your case, below.
Each one replaces the dotfiles in your home folder with links to the files in this repository.

### Your own Mac or Linux server

```console
make
```

On Linux it installs the shell and git configuration only.
It also links the scripts in `bin/`: on a Mac into `~/.local/bin`, on Linux into `/usr/local/bin`, with `sudo`.

### Your own Linux desktop with X11 and i3

```console
make PROFILE=desktop
```

This adds the X11, i3, font and terminal configuration.
It links the scripts in `bin/` into `~/.local/bin`, for you only.

### Your account on a server you share with others

```console
make dotfiles
```

This installs the shell and git configuration only.
Do not run plain `make` there: it changes `/usr/local/bin`, which every user of the server shares.

### An account that several people log into

This is for the admin who sets up such an account, for example `ubuntu`.
Follow [docs/shared-server.md](docs/shared-server.md).

### After installing

On your own computer, restart your shell before you install anything else.
In the terminal where you ran `make`, run:

```console
exec bash -l
```

This replaces the running shell with a new one.
Alternatively, close every open terminal and open a new one.
Only shells started after `make` have `~/.local/bin` on PATH.
An installer that does not find it there, such as Codex's, adds a line to your shell profile: `~/.bash_profile` on a Mac, `~/.bashrc` on Linux.

For upkeep such as freeing disk space, see [docs/maintenance.md](docs/maintenance.md).

The `etc/` folder holds system-wide configuration for a Linux desktop, installed into `/etc` with `sudo`.
It can break a system.
Read what is in `etc/` first, for example `etc/ssh/`.
Then, only on a Linux desktop:

```console
make etc PROFILE=desktop
```

## Customize

Put your own settings, such as your git identity, in a `.extra` file in this folder.
Start from the template, in this repository's folder:

```console
cp extra.example .extra
```

Remove the leading `# ` from the lines you need and fill them in.
`.extra` is not tracked by git.
`make dotfiles` links it into your home folder, so run it again if you create `.extra` after installing.
The shell reads it at startup.

## Per-machine additions

`~/.bashrc` and `~/.bash_profile` are links into this repository, so an installer that appends to them (Homebrew, conda, SDKMAN, uv, ...) edits the tracked files.
Move such lines into `~/.bash_local`.
That file is not tracked, and every interactive or login shell reads it last.
Then restore the tracked files, from this repository's folder:

```bash
git checkout -- .bashrc .bash_profile
```

## Missing applications

This section is for your own computer only.
On a shared server, do not install anything: ask the admin.

`make` also runs `make requirements`, which lists any common tool that is missing.
Install the ones it names.

For Docker, follow [Docker's install guide](https://docs.docker.com/engine/install/) for your distribution.

## SSH Keygen

`make keygen` creates an `ed25519` SSH key for the mail address in your `.extra` file.

## Here be Dragons

This repo is full of features, opinionated configs, scripts, and functions.
I've broken a couple of them after forking (see the `/etc` case).
Each file is fairly documented, if you can understand what the comment is saying.

Things may break unexpectedly because some file somewhere in this repo is overriding some default, you are warned.
Yet, a lot of useful things are introduced, you should really look around (maybe on the original repo).
Every time I do it, I learn something new!

## Other configurations

### `.vim`

For `jessfraz` `.vimrc` and `.vim` dotfiles see [github.com/jessfraz/.vim](https://github.com/jessfraz/.vim).

### `.nanorc`

This repo embeds conf files for `nano`.
Yes, I'm not taking any part in the ``Editor War'': when I code, I don't do it in a terminal.

## Tests

The tests run [shellcheck](https://github.com/koalaman/shellcheck) on every shell file:

```console
make test
```

If `shellcheck` and `file` are installed, the tests use them.
Otherwise they run in an Ubuntu container, which needs Docker and the network.
