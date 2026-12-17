# Architecture

Repository layout, the image, and the GitHub Actions pipeline.

## Layout

```text
.
├── AGENTS.md                         # instructions for agents working on this repository
├── CLAUDE.md                         # imports AGENTS.md for Claude Code
├── bin/claude-py                     # launcher: thin wrapper over podman/docker
├── Containerfile                     # Debian python:3.12-slim + Claude Code + toolchain, non-root user (uid 1000)
├── .env.example                      # runtime env template (copied into the image)
├── versions.json                     # pinned versions (updated by the bot PR)
├── .github/workflows/build.yml       # resolve, native per-arch build + smoke test, manifest, pin updates
├── scripts/
│   ├── check-docs.sh                 # checks the consumer doc examples and the canonical headless block
│   ├── resolve-versions.sh           # resolves Claude Code, CPython 3.12, OR-Tools and yq
│   ├── smoke-test.sh                 # checks a freshly built image on the runner's architecture
│   └── smoke-ortools.py              # CP-SAT model solved by the smoke test
├── config/
│   ├── bin/
│   │   ├── entrypoint.sh             # git identity, skills, cd into the project, OpenCode skill links, exec "$@"
│   │   └── git-credential-*          # per-host git credential helpers (GitHub, GitLab, Forgejo)
│   ├── gitconfig                     # generic identity, credential helpers enabled
│   ├── sudoers.d/claude              # passwordless sudo policy (any user in the container)
│   └── claude/
│       ├── CLAUDE.md                 # → /etc/claude-code/ (the image's methodology, public, no personal data)
│       ├── docs/                     # → /opt/claude-python/docs (agent guides)
│       │   ├── workspace.md
│       │   ├── python.md
│       │   ├── ortools.md
│       │   └── troubleshooting.md
│       └── skills/env-setup/SKILL.md # → /opt/claude-python/skills, refreshed into the volume on start
├── docs/                             # detailed documentation
└── README.md
```

## Image

`Containerfile` starts from the official `python:<3.12.Y>-slim` (Debian,
glibc — OR-Tools publishes manylinux wheels only, see
[Optimization](optimization.md)), installs the [toolchain](toolchain.md),
`uv` from PyPI, the Python tools as `uv tool` environments in `/opt/uv`, the
upstream `yq` binary (sha256-checked), the native Claude Code binary for
glibc (from the npm platform package, sha512-checked) and a non-root `claude`
user (uid/gid 1000 by default, overridable with `--build-arg UID=...
--build-arg GID=...`). The documented run commands make the image's user the
caller's: Podman maps it onto the host user with
`--userns=keep-id:uid=1000,gid=1000`, Docker overrides it with
`--user "$(id -u):$(id -g)"`. The home and `/opt/uv` directories are
world-writable inside the image so that any user the container runs as can
write to them. The Claude Code, Python and yq versions are build args supplied
by the workflow; they are never hardcoded and are recorded as image labels
(`org.claude-code-python.*`).

The layers are ordered by ascending update frequency: the Python base and the
Debian toolchain first, the build-day Python tooling and the occasional `yq`
bump in the middle, the Claude Code layer (which moves on almost every build)
last, and the version labels at the very end. CI builds with a registry layer
cache, and an invalidated layer rebuilds everything after it, so this keeps a
version bump from rebuilding the layers above it.

Two volumes back the home directory at runtime:

- `/home/claude/.claude` (`CLAUDE_CONFIG_DIR`) — the state volume
  `claude-python-state-<user>`: login, history, user settings, user
  `CLAUDE.md` and skills;
- `/home/claude/.cache` — the cache volume `claude-python-cache-<user>`: the
  uv cache, uv-downloaded interpreters and user-installed uv tools (the `UV_*`
  variables point there).

No Claude Code settings are baked (see [Configuration](configuration.md)).
The image bakes:

- `config/claude/CLAUDE.md` → `/etc/claude-code/CLAUDE.md` (the system-level
  instructions: language, plan-driven workflow, Python and OR-Tools rules,
  forges, sudo policy; user and project rules add to it);
- `config/claude/docs/` and `config/claude/skills/` → `/opt/claude-python/`
  (agent guides; skills the entrypoint copies into the state volume on every
  start);
- `config/gitconfig` → `/home/claude/.gitconfig` (generic identity, the
  credential helpers enabled);
- `config/bin/` → `/usr/local/bin/` (the entrypoint and the credential
  helpers, which read the forge tokens from the environment at request time
  and answer only for their own host);
- `.env.example` → `/home/claude/.env.example` (the runtime env template).

The default command is the interactive TUI (`claude`); headless runs pass
`claude -p ...` as the command. See [Usage](usage.md) and
[Headless mode](headless.md).

## CI pipeline

`.github/workflows/build.yml` runs on push to `main`, on a daily schedule, and
on demand (`workflow_dispatch`):

1. `resolve` runs `scripts/check-docs.sh` (consumer doc examples, the
   canonical headless block identical in `AGENTS.md` and `docs/headless.md`)
   and `scripts/resolve-versions.sh`: the `latest` Claude Code on npm, the
   newest OR-Tools on PyPI (which must still ship a `cp312` wheel), the newest
   `python:3.12.Y-slim` tag on Docker Hub and the newest yq release.
2. `build` runs once per architecture on a native runner (`ubuntu-26.04`,
   `ubuntu-26.04-arm`), pushes the image by digest and runs
   `scripts/smoke-test.sh` against it: the default CMD and the labels, the
   Claude Code version, the Python toolchain, the baked methodology and skills,
   the linking of a project's OpenCode skills, and an OR-Tools install that
   solves a CP-SAT model. Signing in needs an account and is not tested.
3. `merge` combines the two digests into the multi-arch tags `latest`,
   `cc-<claude-code>-py<python>` and `<YYYYMMDD>`.
4. `update-pins` opens a pull request updating `versions.json` when the
   resolved versions differ from it; `status` publishes the last-build badge.
   See [Updating](updating.md).
