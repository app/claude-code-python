# claude-code-python

[![Build](https://github.com/app/claude-code-python/actions/workflows/build.yml/badge.svg?branch=main)](https://github.com/app/claude-code-python/actions/workflows/build.yml)
[![Last build](https://img.shields.io/endpoint?url=https%3A%2F%2Fraw.githubusercontent.com%2Fapp%2Fclaude-code-python%2Fstatus%2Fstatus.json)](https://github.com/app/claude-code-python/actions/workflows/build.yml)

A container image that runs [Claude Code](https://code.claude.com) for Python
development, tuned for optimization work with OR-Tools, in isolation: the
agent sees only the project directory you mount. Nothing to install on the host — one run command from
your project directory and the Claude Code TUI opens inside the container.

## Quick start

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

On the first run, sign in with your Claude account: Claude Code prints a
link, you open it in the browser on the host (Google sign-in works as
usual), and paste the code it shows back into the terminal. The login is
kept on the `claude-python-state-<user>` volume; the
`claude-python-cache-<user>` volume keeps the uv cache — see
[Authentication](docs/authentication.md).

To pass secrets, add `--env-file` with a file of `NAME=value` lines. Most
common variables (the full list: [Passing secrets](docs/usage.md#passing-secrets)):

| Variable                  | Purpose                                         |
| ------------------------- | ----------------------------------------------- |
| `CLAUDE_CODE_OAUTH_TOKEN` | subscription token for headless runs (optional) |
| `ANTHROPIC_API_KEY`       | Console API key, billed per token (optional)    |
| `GH_TOKEN`                | GitHub token for git and the `gh` CLI           |

## The image

- **Rolling latest.** GitHub Actions builds and publishes the image to GHCR on
  every push and on a schedule, always with the current Claude Code, CPython
  3.12 patch, OR-Tools-compatible wheels and yq. Tags: `latest`, `cc-<claude-code-version>-py<python-version>`,
  `<YYYYMMDD>` — see [Updating](docs/updating.md).
- **Python toolchain.** CPython 3.12 on Debian, `uv`, ruff, basedpyright,
  mypy, pytest, pre-commit, py-spy, git and the usual agent tooling — see
  [Toolchain](docs/toolchain.md).
- **OR-Tools ready.** glibc base with the runtime libraries OR-Tools needs;
  CI installs it and solves a CP-SAT model on both architectures — see
  [Optimization](docs/optimization.md).
- **Methodology in the image, settings on the volume.** The image carries
  the agent's working rules and skills; Claude Code settings start at the
  defaults and everything you change is kept on the state volume. Your own
  and your projects' rules and skills add to the image's, including
  `AGENTS.md` and skills of projects written for OpenCode — see
  [Configuration](docs/configuration.md).
- **Multi-arch.** Built natively for `linux/amd64` and `linux/arm64`: on an
  Apple Silicon Mac the engine pulls the arm64 variant and runs it natively.
- **Non-root.** The agent never runs as root: on Podman it is the image's
  uid 1000 mapped onto your host user, on Docker your host UID, with a
  restricted sudo policy.

## Three ways to use it

- A human in the TUI — the image default, as in the quick start above.
- A human in the browser or the Claude app — [Remote Control](docs/remote-control.md),
  no published port.
- A script or another agent — headless `claude -p` runs with JSON output; its
  entry point is [AGENTS.md](AGENTS.md) and [Headless mode](docs/headless.md).

## Documentation

| Document                                   | Contents                                                          |
| ------------------------------------------ | ----------------------------------------------------------------- |
| [Installation](docs/installation.md)       | Requirements, the first run, the optional launcher                |
| [Authentication](docs/authentication.md)   | Subscription login, long-lived token, API key                     |
| [Usage](docs/usage.md)                     | Running the container, mounts, passing secrets, command overrides |
| [Configuration](docs/configuration.md)     | Settings, the image's methodology, your own rules and skills      |
| [Remote Control](docs/remote-control.md)   | Driving the session from claude.ai/code or the Claude app         |
| [Headless mode](docs/headless.md)          | `claude -p` for scripts and agents, JSON output                   |
| [Toolchain](docs/toolchain.md)             | Installed tools, Python and uv, language servers                  |
| [Optimization](docs/optimization.md)       | OR-Tools, solvers, container resources                            |
| [Architecture](docs/architecture.md)       | Repository layout, the image, the GitHub Actions pipeline         |
| [Updating](docs/updating.md)               | How versions are resolved and how image releases work             |
| [Security notes](docs/security.md)         | Trust model, network and secret handling                          |
| [Troubleshooting](docs/troubleshooting.md) | Common errors and fixes                                           |
