# Configuration

Where Claude Code's settings, the image's methodology and your own rules and
skills live, and how to change them.

## Settings live on the state volume

The image bakes no Claude Code settings: every session starts with Claude
Code's defaults (permission prompts, theme, model). Whatever you change in the
TUI — `/config`, `/model`, `/permissions`, the permission mode with
`shift+tab`, installed plugins — is written to `/home/claude/.claude`
(`CLAUDE_CONFIG_DIR`), the `claude-python-state-<user>` volume, and applies to every
later run and project.

Per-project settings go into the project as usual
(`.claude/settings.json`, `.claude/settings.local.json`, `CLAUDE.md`); they are
part of the mounted directory.

The image sets only what Claude Code and uv need to run in this container, as
environment variables:

| Variable                                                                  | Value                       | Why                                                                           |
| ------------------------------------------------------------------------- | --------------------------- | ----------------------------------------------------------------------------- |
| `CLAUDE_CONFIG_DIR`                                                       | `/home/claude/.claude`      | keeps all Claude Code state on the volume                                     |
| `DISABLE_AUTOUPDATER`                                                     | `1`                         | the binary is part of the image; updates come with images                     |
| `UV_CACHE_DIR`, `UV_PYTHON_INSTALL_DIR`, `UV_TOOL_DIR`, `UV_TOOL_BIN_DIR` | under `/home/claude/.cache` | the uv cache, downloaded interpreters and user tools live on the cache volume |

## Methodology from the image

The image carries the agent's working rules — the reference methodology — and
they update with every image:

- `/etc/claude-code/CLAUDE.md` — system-level instructions, loaded in every
  session: replies in your language, code and commits in English,
  plan-driven work in `./tmp/PLAN.md`, the toolchain and the sudo policy
  (source: [config/claude/CLAUDE.md](../config/claude/CLAUDE.md));
- the `env-setup` skill — offers the `.env` template when a token is missing
  (source: [config/claude/skills/](../config/claude/skills/)); the entrypoint
  refreshes it in `/home/claude/.claude/skills/` on every start;
- agent guides in `/opt/claude-python/docs/`.

They are read-only in the container; change them in this repository.

## Your own rules and skills

Everything Claude Code reads on top of the image's methodology works as
usual, and project rules written for OpenCode keep working. Claude Code
loads all of these together; where a more specific rule contradicts the
image's, tell it so in that rule and it takes precedence:

| Scope                  | Rules                                      | Skills                                                                        |
| ---------------------- | ------------------------------------------ | ----------------------------------------------------------------------------- |
| a project (in its git) | `CLAUDE.md`, `AGENTS.md`, `.claude/rules/` | `.claude/skills/`, `.opencode/skills/`, `.opencode/skill/`, `.agents/skills/` |
| a project, just you    | `CLAUDE.local.md`                          | —                                                                             |
| you, every project     | `/home/claude/.claude/CLAUDE.md` (volume)  | `/home/claude/.claude/skills/` (volume)                                       |

The project files are part of the mounted directory; the user-level ones are
on the `claude-python-state-<user>` volume. The image never changes them.
`/memory` in the TUI opens the loaded rule files for editing.

### Projects written for OpenCode

Claude Code natively reads only `CLAUDE.md` and `.claude/skills/`. So that
an OpenCode project works unchanged:

- **`AGENTS.md`** — the image's methodology tells the agent to read the
  project's `AGENTS.md` (and the ones in subdirectories it works in) at the
  start of every session and follow it as the project's rules. This is an
  instruction to the model, not a loader: for a guarantee, add a `CLAUDE.md`
  with the single line `@AGENTS.md` to the project.
- **Skills** in `.opencode/skills/`, `.opencode/skill/` or `.agents/skills/` —
  on every start the entrypoint links the working project's skills into
  `/home/claude/.claude/skills/` as `<project>-<skill>` symlinks, removing the
  links of previously opened projects. A skill the project also has in
  `.claude/skills/` is left to Claude Code. The project's files are not
  touched; skills of read-only sibling mounts are not linked.

## The cache volume

`claude-python-cache-<user>` is mounted at `/home/claude/.cache`. It holds
the uv cache (`uv`), interpreters downloaded by `uv python install`
(`uv-python`) and tools installed with `uv tool install` (`uv-tools`, on the
`PATH`), so large wheels such as OR-Tools are downloaded once. It holds no
secrets and can be removed at any time; the next run fills it again:

```bash
podman volume rm claude-python-cache-$(id -un)
```

Without the `-v ...:/home/claude/.cache` mount everything still works; every
new container just downloads its dependencies again.

## Python language server

`basedpyright` (with its language server, also available as
`pyright-langserver`) and `ruff server` are installed in the image. To let
Claude Code use the language server for diagnostics and code navigation,
install the official Python LSP plugin once in the TUI (it is kept on the
state volume):

```text
/plugin install pyright-lsp@claude-plugins-official
```

The plugin starts `pyright-langserver`, which in this image is basedpyright.
Without the plugin the agent runs `basedpyright`, `mypy` and `ruff` as
commands.

## Related

- [Usage: mounts](usage.md#mounts)
- [Security notes](security.md)
