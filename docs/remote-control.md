# Remote Control

Remote Control is the replacement for a web UI: it lets you drive a Claude
Code session running in the container from a browser at
[claude.ai/code](https://claude.ai/code) or from the Claude mobile app. The
container opens an outbound connection to Anthropic, so no port is published
and the isolation stays the same.

It requires the [subscription login](authentication.md#subscription-login-recommended);
it does not work with `ANTHROPIC_API_KEY`. See the Claude Code documentation
on [Remote Control](https://code.claude.com/docs/en/remote-control) for the
current details.

## From a running session

In the TUI, type `/remote-control`. The session gets a link (and a QR code)
that opens it on claude.ai/code or in the app; you can continue in the
terminal and in the browser alternately.

## As a standalone container

Start the container in Remote Control mode from the project directory and
keep it running (Docker: `--user "$(id -u):$(id -g)"` instead of `--userns`):

```bash
podman run -it --rm --pull=always --name "claude-rc-$$" --userns=keep-id:uid=1000,gid=1000 \
  -v "$PWD:/home/claude/projects/$(basename "$PWD")" \
  -v claude-python-state-$(id -un):/home/claude/.claude \
  -v claude-python-cache-$(id -un):/home/claude/.cache \
  --detach-keys="ctrl-],ctrl-q" \
  ghcr.io/app/claude-code-python:latest claude remote-control
```

Open the printed link, or find the session in the session list on
claude.ai/code. Detach with `ctrl-]` `ctrl-q` to leave it running in the
background; stop it with `ctrl-c` in the attached terminal, or from another
one:

```bash
name="$(podman ps --format '{{.Names}}' | grep '^claude-rc-' | head -n1)"
podman stop "$name"
```

The session works only while the container runs. The conversation is relayed
through Anthropic's servers and is visible in your claude.ai account.

## Related

- [Authentication](authentication.md)
- [Security notes](security.md#network)
