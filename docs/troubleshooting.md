# Troubleshooting

Common errors and fixes.

## The TUI does not start or looks broken

- The TUI needs an interactive terminal: run the container with `-it`.
- No colors or a garbled screen: `TERM` is inherited from the calling
  environment, so make sure it is set on the host (for example
  `xterm-256color`).
- `ctrl-p` does nothing: the run command lacks
  `--detach-keys="ctrl-],ctrl-q"`. The engines' default detach sequence is
  `ctrl-p ctrl-q`, so the engine waits for `ctrl-q` and the key never
  reaches the TUI.
- Claude Code starts at `/home/claude/projects` instead of your project:
  expected when several projects are mounted (or none). Add
  `--workdir /home/claude/projects/<name>` to the run command.
- The local image is stale: the documented run commands carry `--pull=always`
  and refresh from the registry on every run. A custom command without the
  flag reuses the local image — add `--pull=always` to it, or run
  `podman pull ghcr.io/app/claude-code-python:latest` and start again.

## Login problems

- Every run asks to sign in again: the state volume is not mounted. Add
  `-v claude-python-state-$(id -un):/home/claude/.claude` (every documented command
  carries it).
- The sign-in link does not open: the container has no browser, so open the
  printed link on the host — ctrl-click (cmd-click) in the terminal, or copy
  it whole. If copying broke the link across lines, run `/login` again and
  click it instead.
- "No subscription" or a login that does not enable Claude Code: Claude Code
  needs a Pro, Max, Team or Enterprise plan; otherwise use an API key (see
  [Authentication](authentication.md#api-key)).
- Usage is billed to the API instead of the subscription: `ANTHROPIC_API_KEY`
  is set in the env file or the shell and takes precedence. Remove it and
  restart.
- Headless runs fail with an authentication error: sign in once in the TUI
  with the same state volume, or pass `CLAUDE_CODE_OAUTH_TOKEN`; see
  [Headless mode](headless.md#authentication).

## Git operations fail

- Git over HTTPS is authenticated by the baked credential helpers from the
  tokens in the container environment: `GH_TOKEN` or `GITHUB_TOKEN` (GitHub),
  `GITLAB_TOKEN` (+ `GITLAB_HOST`) and `FORGEJO_TOKEN` (+ `FORGEJO_URL`).
  Check that the token for the host you push to is set.
- Commits use the `GIT_AUTHOR_*` / `GIT_COMMITTER_*` variables or the baked
  generic identity; set the variables in the env file.
- Permission denied on files in the project or on the state volume: the run
  command must carry the user mapping — `--userns=keep-id:uid=1000,gid=1000`
  (Podman) or `--user "$(id -u):$(id -g)"` (Docker).

## Slow or repeated downloads

- Every run downloads the dependencies again: the cache volume is missing.
  Add `-v claude-python-cache-$(id -un):/home/claude/.cache` (every
  documented command carries it); see
  [Configuration](configuration.md#the-cache-volume).
- OR-Tools fails to install or crashes: see
  [Optimization](optimization.md) and the agent's troubleshooting guide.

## In-container problems

The agent inside the container follows its own guides, baked at
`/opt/claude-python/docs/` (source:
[config/claude/docs/](../config/claude/docs/)): OR-Tools installs, uv
environments, Claude Code diagnostics and other in-container issues. Ask
the agent, or read the guide in the repository.

## The image looks stale

- Pull the tag you expect: `docker pull ghcr.io/app/claude-code-python:latest`
  and compare the labels with the current pins in `versions.json`.
- To force a new build without waiting for the schedule, run the `Build`
  workflow from the repository's Actions page.
