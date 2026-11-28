# Security notes

## Trust model

- The container is the security boundary. The agent sees only what you mount
  — the project directory, the state volume and the cache volume — and the
  variables you pass.
  It does not see the rest of the host file system, your SSH agent, cloud
  credentials or the host browser.
- Claude Code never runs as root: in every documented mode it is the image's
  built-in user, uid/gid 1000 (Podman maps it onto your host user with
  `--userns=keep-id:uid=1000,gid=1000`; Docker runs it as your host UID with
  `--user "$(id -u):$(id -g)"`). That user has passwordless sudo; the policy
  is broad by design (`NOPASSWD: ALL`) and constrained by the usage rules in
  the image's `CLAUDE.md` (see [Configuration](configuration.md)). Container root maps to a subuid on
  the host (rootless Podman). Treat the agent as able to do anything the
  container can.
- Permission prompts follow Claude Code's defaults. If you relax them
  (`shift+tab`, `/permissions`, `--permission-mode`), the choice is kept on
  the state volume and applies to every project you open with it — the
  container is what limits the damage, not the prompts.
- The project is mounted read-write and the agent can rewrite its git
  history. Commit or push your own work before giving the agent a large task.

## Network

- The container has the engine's default network: outbound access to the
  internet, no published ports. Claude Code needs outbound HTTPS to the
  Anthropic API; package installs need the registries.
- `--network none` is not an option (Claude Code cannot reach its API). To
  restrict egress, run the container on a network whose firewall or proxy
  allows only the hosts the task needs.
- The agent can send project contents anywhere it can reach. Only mount
  projects the agent may read.
- [Remote Control](remote-control.md) relays the session through
  Anthropic's servers to your claude.ai account; it opens no inbound port.

## Secrets

- Secrets live only on the host or on the state volume: the runtime env file
  (`chmod 600`), the calling environment, or the login stored by `claude`
  (`/home/claude/.claude/.credentials.json`). Nothing secret is baked into the
  image; the image ships the documented template
  (`/home/claude/.env.example`) instead.
- Every process in the container, including the agent, sees the forwarded
  variables. A forge token (`GH_TOKEN`, `GITLAB_TOKEN`, `FORGEJO_TOKEN`) is
  usable by the agent for anything that token can do — prefer a dedicated
  token with the minimum scopes. The git credential helpers offer each token
  only to its own host and never write it to disk.
- `UV_INDEX_URL` may carry an index token in the URL; prefer a read-only
  token.
- The cache volume (`claude-python-cache-<user>`) holds downloaded packages
  and tools only, no secrets.
- `CLAUDE_CODE_OAUTH_TOKEN` and the stored login grant access to your Claude
  subscription; `ANTHROPIC_API_KEY` spends Console credits. Treat the state
  volume (`claude-python-state-<user>`) and the env file as sensitive.
- Never commit a `.env` file. The `env-setup` skill keeps the agent from
  writing secrets into the repository and reminds about `chmod 600`.
