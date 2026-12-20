# Installation

How to open the first session. There is nothing to install: the image is
pulled automatically on the first run, and Claude Code runs inside the
container.

## Requirements

- [Docker](https://www.docker.com/) or [rootless Podman](https://podman.io/).
  For Podman, enable subuid mappings so the
  `--userns=keep-id:uid=1000,gid=1000` flag works (`subuid`/`subgid` entries
  in `/etc/subuid` and `/etc/subgid`).
- An x86_64 or arm64 host: the image is multi-arch (`linux/amd64`,
  `linux/arm64`), so it runs natively on x86_64 machines and Apple Silicon
  Macs — no emulation flag needed.
- A Claude subscription (Pro, Max, Team or Enterprise) or an Anthropic
  Console API key — see [Authentication](authentication.md).

## Open the first session

From the project directory you want the agent to work in:

Podman:

```bash
podman run -it --rm --pull=always --name "claude-$$" --userns=keep-id:uid=1000,gid=1000 \
  -v "$PWD:/home/claude/projects/$(basename "$PWD")" \
  -v claude-python-state-$(id -un):/home/claude/.claude \
  -v claude-python-cache-$(id -un):/home/claude/.cache \
  --detach-keys="ctrl-],ctrl-q" \
  ghcr.io/app/claude-code-python:latest
```

Docker (the same, with `--user` instead of `--userns`):

```bash
docker run -it --rm --pull=always --name "claude-$$" --user "$(id -u):$(id -g)" \
  -v "$PWD:/home/claude/projects/$(basename "$PWD")" \
  -v claude-python-state-$(id -un):/home/claude/.claude \
  -v claude-python-cache-$(id -un):/home/claude/.cache \
  --detach-keys="ctrl-],ctrl-q" \
  ghcr.io/app/claude-code-python:latest
```

`--userns=keep-id:uid=1000,gid=1000` (Podman) maps the image's built-in user
(uid 1000) onto your host user, so files the agent creates are uid 1000 in
the container and yours on the host; the Docker command passes `--user
"$(id -u):$(id -g)"` instead, running the agent as your host UID directly.

The TUI opens inside the container, in your project (mounted read-write at
`/home/claude/projects/<name>`). On the first run Claude Code walks through
its setup: theme, [sign-in](authentication.md#subscription-login-recommended),
trusting the project folder and accepting the autonomous permission mode.
The answers and the login are kept on the `claude-python-state-<user>`
volume (one per user), so later runs go straight to the prompt; the
`claude-python-cache-<user>` volume keeps the uv cache, so dependencies such
as OR-Tools are downloaded once.

## The launcher (optional)

The repository ships `bin/claude-py`, a thin wrapper over podman/docker for
people who prefer a shorter command: it resolves the engine (Podman first,
override with `CLAUDE_PY_ENGINE`), mounts the current project and the
`claude-python-state-<user>` volume, finds the env file on its own
(`CLAUDE_PY_ENV_FILE` → `./.env` → `~/.config/claude-code-python/env`),
and passes all remaining arguments to `claude` unchanged. Like the commands
above it refreshes the rolling image before every run (`--pull=always`); a
`CLAUDE_PY_IMAGE` override must therefore be pullable from a registry. Fetch
the single file from the repository and install it:

```bash
curl -fsSL https://raw.githubusercontent.com/app/claude-code-python/main/bin/claude-py \
  -o /tmp/claude-py
install -m755 /tmp/claude-py "$HOME/.local/bin/claude-py"
```

Then run `claude-py` from the project directory (`claude-py -r ../other-model`
mounts a sibling read-only, `claude-py --continue` resumes the last
conversation, `claude-py -p "..."` runs [headless](headless.md),
`claude-py bash` opens a shell). It is optional: every launcher flag has a
plain `run` equivalent shown in [Usage](usage.md).

## Image tags

The image is published to GHCR by the GitHub Actions workflow. Tags:
`latest`, `cc-<claude-code-version>-py<python-version>` (the exact toolchain
combination) and `<YYYYMMDD>` (build date). See [Updating](updating.md) for
how versions are chosen.

## Uninstall

Remove the image and the state volume (the volume holds your login):

```bash
podman rmi ghcr.io/app/claude-code-python:latest
podman volume rm claude-python-state-$(id -un) claude-python-cache-$(id -un)
```
