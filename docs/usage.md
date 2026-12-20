# Usage

Running the container: the TUI, mounts, secrets and other commands.

## Open the TUI (default)

The default command is the interactive Claude Code TUI inside the container.
From the project directory:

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

Both commands carry `--pull=always`: the rolling `latest` tag is refreshed
from GHCR before every run, so the frequently rebuilt image never goes stale
(see [Updating](updating.md)).

For CPU-heavy solver runs add `--cpus` and `--memory` (see
[Optimization](optimization.md#resources)). Both commands name the container `claude-<PID>` — `claude-` plus the PID of
the process that ran the command — so several containers can run side by
side without a name collision. A running container is found the same way
(Docker: the same command with `docker ps`):

```bash
podman ps --format "table {{.ID}}\t{{.Status}}\t{{.Names}}" | grep claude
```

No published port and nothing installed on the host. When the project is the
only project mount, Claude Code starts inside it. Arguments for `claude` go
after the image name, for example `claude --continue` to resume the last
conversation in this project. If you have a `.env` file (see
[Passing secrets](#passing-secrets)), add `--env-file .env`. The optional
[launcher](installation.md#the-launcher-optional) wraps exactly this.

## Terminal

The TUI is a full-screen app, so copying between it and the host clipboard
goes through your terminal. Standard terminals (GNOME Terminal, Terminal.app)
work; for clickable sign-in links and full clipboard access, kitty (Linux)
and iTerm2 (macOS, enable _Settings → General → Selection → "Applications in
terminal may access clipboard"_) work best.

## Mounts

| Host path                           | Container path                 | Purpose                                                                    |
| ----------------------------------- | ------------------------------ | -------------------------------------------------------------------------- |
| your project directory              | `/home/claude/projects/<name>` | the agent's working project; Claude Code starts inside it when it is alone |
| `claude-python-state-<user>` volume | `/home/claude/.claude`         | login, conversation history, user settings, plugins and skills             |
| `claude-python-cache-<user>` volume | `/home/claude/.cache`          | the uv cache, downloaded interpreters, user-installed uv tools             |

- The cache volume is optional but saves downloading large wheels such as
  OR-Tools on every run; see [Configuration](configuration.md#the-cache-volume).
- The project directory is the only part of the host file system the agent
  can see. Do not mount more than the task needs (see
  [Security notes](security.md)).
- User mapping: `--userns=keep-id:uid=1000,gid=1000` (Podman) runs the agent
  as the image's built-in user, uid/gid 1000, mapped onto your host user, so
  files it creates — in the project and on the state volume — are yours on
  the host. Docker has no user mapping, so its commands pass
  `--user "$(id -u):$(id -g)"` instead, with the same ownership outcome.
- `--detach-keys="ctrl-],ctrl-q"` moves the engine's detach sequence off the
  default `ctrl-p ctrl-q`, which would swallow `ctrl-p` in the TUI.
- Mount sibling projects read-only with extra `-v` mounts under
  `/home/claude/projects/`, for example
  `-v ../other-model:/home/claude/projects/other-model:ro` (the launcher's `-r`
  flag wraps this). With several project mounts, Claude Code starts at the
  projects root; start in a specific one with
  `--workdir /home/claude/projects/<name>`.

## Passing secrets

Secrets are never baked into the image; they are passed at runtime:

```bash
--env-file path/to/env            # one NAME=value per line
-e GH_TOKEN=...                   # or individual variables
```

By convention the file lives in the project directory (`.env`, listed in
`.gitignore`, `chmod 600`); the optional
[launcher](installation.md#the-launcher-optional) finds it on its own. The
template documenting every variable lives in the repository root
(`.env.example`) and inside the image at `/home/claude/.env.example`.
Variable reference:

| Variable                                     | Required | Purpose                                                                  |
| -------------------------------------------- | -------- | ------------------------------------------------------------------------ |
| `CLAUDE_CODE_OAUTH_TOKEN`                    | no       | subscription token from `claude setup-token`, for headless runs          |
| `ANTHROPIC_API_KEY`                          | no       | Console API key, billed per token; wins over the subscription login      |
| `GH_TOKEN`                                   | no       | GitHub token for git over HTTPS and the `gh` CLI                         |
| `GITHUB_TOKEN`                               | no       | GitHub token, used when `GH_TOKEN` is empty                              |
| `GITLAB_TOKEN`                               | no       | GitLab token for git, the `glab` CLI and the API                         |
| `GITLAB_HOST`                                | no       | self-hosted GitLab host (default `https://gitlab.com`), read by glab too |
| `FORGEJO_URL`                                | no       | Forgejo/Gitea instance URL, required for `FORGEJO_TOKEN`                 |
| `FORGEJO_TOKEN`                              | no       | Forgejo token for git and the REST API                                   |
| `UV_INDEX_URL`                               | no       | private package index for `uv` (may contain a token)                     |
| `GIT_AUTHOR_NAME` / `GIT_AUTHOR_EMAIL`       | no       | author identity for commits                                              |
| `GIT_COMMITTER_NAME` / `GIT_COMMITTER_EMAIL` | no       | committer identity for commits                                           |

None is required for the TUI: the usual sign-in is interactive, see
[Authentication](authentication.md). When the agent is running and a token
is missing, it can offer to copy the template into the working folder (the
`env-setup` skill). Never commit or print secrets.

## Other commands

The entrypoint execs the command you pass, so any `claude` command or a shell
works — append it to the run command:

```bash
podman run -it --rm --pull=always --name "claude-$$" --userns=keep-id:uid=1000,gid=1000 \
  -v "$PWD:/home/claude/projects/$(basename "$PWD")" \
  -v claude-python-state-$(id -un):/home/claude/.claude \
  -v claude-python-cache-$(id -un):/home/claude/.cache \
  --detach-keys="ctrl-],ctrl-q" \
  ghcr.io/app/claude-code-python:latest \
  claude -p "Explain this repository"
```

That is a one-shot headless prompt; see [Headless mode](headless.md). For a
shell inside the container, replace the command with `bash`.
