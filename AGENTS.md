# Agent instructions

This file is the entry point for agents working on a host: install and run the
image, drive it headless, and work on this repository. Humans start at
[README.md](README.md); the reference documentation for container users is in
[docs/](docs/).

## Install and run

Requirements: rootless Podman or Docker on the host. Check first:

```bash
command -v podman || command -v docker
```

If neither is installed, stop and ask the user; do not install a container
engine unsolicited.

From the project directory the agent should work in (`podman`; with Docker,
replace `--userns=keep-id:uid=1000,gid=1000` with
`--user "$(id -u):$(id -g)"`):

```bash
podman run -it --rm --pull=always --userns=keep-id:uid=1000,gid=1000 \
  --name "claude-$$" \
  -v "$PWD:/home/claude/projects/$(basename "$PWD")" \
  -v claude-python-state-$(id -un):/home/claude/.claude \
  -v claude-python-cache-$(id -un):/home/claude/.cache \
  --detach-keys="ctrl-],ctrl-q" \
  ghcr.io/app/claude-code-python:latest
```

That starts the Claude Code TUI for the user. The project is mounted
read-write; the `claude-python-state-<user>` volume keeps the login and the
conversation history, the `claude-python-cache-<user>` volume the uv cache.
Signing in is interactive and done by the user (see
[Authentication](docs/authentication.md)); never ask for account passwords.
See [Installation](docs/installation.md) and [Usage](docs/usage.md) for
mounts and other commands.

Secrets: put `NAME=value` lines in `.env` and add `--env-file .env`; never
print or commit them. The variable table is in
[Usage](docs/usage.md#passing-secrets).

## Drive the image headless

There is no server: each `claude -p` run is a container that works on the
mounted project and prints the result. It needs a login on the state volume
or `CLAUDE_CODE_OAUTH_TOKEN` / `ANTHROPIC_API_KEY` in the environment. The
block needs `jq` on the host; the canonical copy is in
[docs/headless.md](docs/headless.md#flow-scripts-agents):

<!-- canonical: headless-flow -->

```bash
IMAGE=ghcr.io/app/claude-code-python:latest
claude_run() {
  podman run --rm -i --pull=always --userns=keep-id:uid=1000,gid=1000 \
    -v "$PWD:/home/claude/projects/$(basename "$PWD")" \
    -v claude-python-state-$(id -un):/home/claude/.claude \
    -v claude-python-cache-$(id -un):/home/claude/.cache \
    "$IMAGE" claude "$@"
}

# One prompt, JSON result (result text, session_id, cost, usage)
OUT=$(claude_run -p "Summarize this repository" --output-format json)
echo "$OUT" | jq -r .result

# Continue the same conversation
SESSION=$(echo "$OUT" | jq -r .session_id)
claude_run -p --resume "$SESSION" "List the open TODOs" --output-format json | jq -r .result

# Stream events as JSON lines while the agent works
claude_run -p "Run the tests and fix failures" --output-format stream-json --verbose
```

<!-- /canonical: headless-flow -->

## Work on this repository

This repository is the home of a container image that runs
[Claude Code](https://code.claude.com) for Python development (OR-Tools
optimization work). GitHub Actions builds and publishes the image to GHCR on
every push to `main`, on a schedule, and on demand. Read [docs/architecture.md](docs/architecture.md)
for the layout and the pipeline, and [docs/updating.md](docs/updating.md) for
versioning.

### Environment limits

- Docker and Podman are not available in the default working environment. The
  image is built only by the GitHub Actions workflow, so validate changes
  statically and let CI build them.
- Run the static checks below after touching the corresponding file types;
  they must pass before committing.

| File types                    | Check                                                                       |
| ----------------------------- | --------------------------------------------------------------------------- |
| `*.sh`, `bin/claude-py`       | `shellcheck` and `shfmt -i 2 -d` (must print no diff)                       |
| `*.md`                        | `prettier --check --prose-wrap preserve --embedded-language-formatting off` |
| `*.yml`, `*.yaml` (workflows) | `yq -e . file`                                                              |
| `*.json`                      | `jq . file`                                                                 |
| docs examples                 | `bash scripts/check-docs.sh`                                                |

Format changed Markdown with
`prettier --write --prose-wrap preserve --embedded-language-formatting off`
before committing; it pads tables so they stay aligned in a terminal.

## Rules

- **No baked Claude Code settings.** Settings stay at Claude Code's
  defaults and live on the state volume; the image only sets the environment
  variables listed in [Configuration](docs/configuration.md). The image
  carries the methodology (`/etc/claude-code/CLAUDE.md`, its skills); user
  and project rules and skills must keep working on top of it.
- **Versions are never hardcoded** in the `Containerfile` or the workflow.
  `scripts/resolve-versions.sh` resolves the current Claude Code, CPython 3.12
  patch, OR-Tools and yq at CI time; `versions.json` is the pinned record and
  is updated only by the `update-pins` bot PR.
- **Secrets are host-side only.** Never commit a `.env` file, never print or
  echo tokens. `.env.example` is the template; it is baked into the image at
  `/home/claude/.env.example` for the `env-setup` agent skill.
- **Documentation:** English, in `docs/` as short single-topic pages; link
  every page from the README index and cross-link related pages. Keep
  `README.md` at 100 lines or fewer. Update the affected docs in the same
  change as behavior, configuration, or setup.
- **Commits:** English, Conventional Commits (`feat:`, `fix:`, `docs:`,
  `chore:`, ...). Commit after each logical change, not one giant commit.
- **Two instruction files are different things.** The root `AGENTS.md` (and
  `CLAUDE.md`, which imports it) is for agents working on this repository.
  `config/claude/CLAUDE.md` is baked into the image as
  `/etc/claude-code/CLAUDE.md` and instructs the agent that runs inside it,
  for Python work. Do not mix their concerns.

## After pushing

The push to `main` triggers the `Build` workflow. Watch the run (GitHub
Actions or `gh run list` / `gh run watch`), and on failure read the logs
(`gh run view <id> --log`) before changing anything. The smoke test checks
that the published image defaults to the Claude Code TUI, reports the
resolved Claude Code and Python versions, runs the Python tooling, solves a
CP-SAT model with a freshly installed OR-Tools, and carries the methodology,
guides and skills.
