# The shared GB10 machine

Rules and files for the shared GB10 machine (NVIDIA GB10, the chip in the DGX Spark).
The general rules in `server-good-practice.md` apply here too.
This page adds what is particular to this machine.
Everything here is for the people who use the machine, except the last section, "For the admin".
"The admin" is the person who gave you your account.
On the machine, both pages are in `/usr/local/share/doc/gpu-server/`.
In this repository, the general rules are in `docs/`.

| File | What it is |
| - | - |
| `README.md` | This page |
| `20-gpu-etiquette` | The login message, shown at SSH and console logins (installed by the admin) |
| `compose.yaml` | A template for running Ollama as yourself |

## Check before you start

Large jobs run one at a time.
Before you start one, check that nobody else is running one:

```console
who
nvidia-smi
free -h
```

If someone is, agree with them before you start.
To plan a long job ahead, use the channel your group agreed on.
If you do not know it, ask the admin.

## Memory: one pool, no limit on the GPU side

The CPU and the GPU share one pool of memory, about 121 GiB usable.
Memory a model takes on the GPU is not counted by any container limit: `--memory` and `mem_limit` cap only the CPU side.
A model that does not fit can freeze the machine for everyone.

- Before you start, check what is free with `free -h` and `nvidia-smi`.
  In `free -h`, read `available`.
  `nvidia-smi` shows "Memory-Usage: Not Supported" on this chip: that is normal.
  Its process list at the bottom shows how much GPU memory each process holds.
- Keep one model loaded at a time.
- Stop what you started as soon as you are done.
- To find whose process holds GPU memory, take its PID from `nvidia-smi`.
  A container run as its user shows that user's name:

  ```console
  ps -o user=,pid=,cmd= -p <pid>
  ```

  A container run as root shows `root` instead.
  To find which container it is, `docker top <container>` lists each container's PIDs.

## Model weights

Keep your model weights in `/srv/models/$USER`.
The admin creates that folder for you.
If it does not exist, ask the admin.
That keeps them in one known place: if the disk fills, everyone can see whose folder grew.

```console
du -sh /srv/models/*
```

Weights are not shared between people.

## Containers

- Run containers as yourself where the image allows it (`--user "$(id -u):$(id -g)"`), so the files they write belong to you.
- Plain `docker run` must use the `shared` network: on Docker's default network, containers cannot resolve names on this machine's network.

  ```console
  docker run --network shared ...
  ```

  Compose creates a network of its own for each project, so it needs nothing extra.

## Ollama, from the template

Run your own Ollama with the Compose template, `compose.yaml`.
The commands below download it.
Once, in a folder of yours:

```console
mkdir -p ~/services/ollama
cd ~/services/ollama
curl -fsSLO https://raw.githubusercontent.com/kuzeko/dotfiles/main/docs/gpu-server/compose.yaml
mkdir -p "/srv/models/$USER/ollama"
printf 'UID=%s\nGID=%s\nOLLAMA_PORT=<port>\n' "$(id -u)" "$(id -g)" > .env
```

Create the `ollama` folder yourself, as above: if it is missing, Docker creates it owned by root, and Ollama running as you cannot write to it.
The `.env` file is needed because bash does not export `UID` and does not set `GID`.
For `<port>`, pick one above 11434 that nothing listens on yet:

```console
ss -ltn
```

Then:

```console
docker compose up -d
docker compose exec ollama ollama pull <model>
docker compose down
```

The template sets the project name to `$USER-ollama`, so `-p` is not needed for it.
Ollama keeps a model loaded for 5 minutes after its last use.
It holds one model at a time.
Reach it from your laptop through an SSH tunnel to `127.0.0.1:<port>`.

## For the admin

Install the login message and the guidelines, from a clone of this repository:

```console
sudo install -m 755 docs/gpu-server/20-gpu-etiquette /etc/update-motd.d/
sudo install -D -m 644 docs/gpu-server/README.md /usr/local/share/doc/gpu-server/README.md
sudo install -D -m 644 docs/server-good-practice.md /usr/local/share/doc/gpu-server/server-good-practice.md
```

Run the same lines again after the documents change.

Give a new person access to containers and a model folder:

```console
sudo usermod -aG docker <name>
sudo mkdir -p /srv/models/<name>
sudo chown <name>:<name> /srv/models/<name>
```

The `shared` network, once:

```console
docker network create shared
```
