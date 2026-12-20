# Headless mode

For scripts and other agents: `claude -p` (print mode) runs one prompt
non-interactively in the container, works on the mounted project, prints the
answer and exits. There is no server and no open port.

## Authentication

A headless run uses the login on the state volume, so sign in once in the
TUI first, or pass `CLAUDE_CODE_OAUTH_TOKEN` (from `claude setup-token`) or
`ANTHROPIC_API_KEY` through `--env-file`. See
[Authentication](authentication.md).

## Flow (scripts, agents)

Run from the project directory (`jq` is assumed on the host; with Docker,
replace `--userns=keep-id:uid=1000,gid=1000` with `--user "$(id -u):$(id -g)"`):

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

The session history lives on the state volume, so `--resume` works across
container runs. Useful flags: `--max-turns N` to bound the work,
`--model <name>` to pick a model, `--append-system-prompt "..."` for extra
instructions. A headless run cannot answer permission prompts, so tools that
need approval are refused: allow what the run needs with `--allowedTools`
(for example `--allowedTools "Bash(uv run pytest:*)" Edit`), or pass
`--permission-mode acceptEdits` or `bypassPermissions` for a run you trust
(see [Security notes](security.md)).

## Related

- [Usage: other commands](usage.md#other-commands)
- [AGENTS.md](../AGENTS.md) — the entry point for agents on the host
