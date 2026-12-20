# Authentication

Claude Code inside the container signs in to your Claude account the same
way it does on a remote machine over SSH: the container has no browser, so
the browser step happens on the host. Your account password (or your Google
password, if you signed up with Google) is never entered in the container.

## Subscription login (recommended)

Requires a Claude Pro, Max, Team or Enterprise subscription.

1. Start the TUI (see [Installation](installation.md#open-the-first-session))
   with the state volume mounted — without it the login is lost on exit.
2. Pick **Claude account with subscription** (or type `/login` later).
3. Claude Code prints a sign-in link. Open it in the browser on the host:
   most terminals open it with ctrl-click (cmd-click on macOS).
4. Sign in as usual — "Continue with Google" works — and authorize Claude
   Code.
5. The page shows a code. Paste it back into the terminal.

The credentials are stored in `/home/claude/.claude/.credentials.json` on the
`claude-python-state-<user>` volume and refreshed automatically; later runs start
signed in. `/logout` in the TUI signs out, removing the volume forgets
everything:

```bash
podman volume rm claude-python-state-$(id -un)
```

If the link breaks when copied (line wrapping in some terminals), open it by
clicking instead of copying, or run `/login` again.

## Long-lived token (headless runs)

`claude setup-token` creates a long-lived OAuth token for your subscription
through the same browser flow. Run it once in the container:

```bash
podman run -it --rm --pull=always --userns=keep-id:uid=1000,gid=1000 \
  --detach-keys="ctrl-],ctrl-q" \
  ghcr.io/app/claude-code-python:latest claude setup-token
```

Put the printed token into the env file as `CLAUDE_CODE_OAUTH_TOKEN=...`
and pass `--env-file`. This suits [headless runs](headless.md), CI-like
scripts and runs without the state volume. The token grants access to your
account: keep the file `chmod 600` and never commit it.

## API key

An [Anthropic Console](https://console.anthropic.com) API key in
`ANTHROPIC_API_KEY` works too, billed per token separately from any
subscription. When the variable is set, it takes precedence over the
subscription login (the TUI asks once whether to use it), so leave it unset
if you want to work on your subscription.

## Related

- [Usage: passing secrets](usage.md#passing-secrets)
- [Security notes](security.md)
- [Troubleshooting: login](troubleshooting.md#login-problems)
