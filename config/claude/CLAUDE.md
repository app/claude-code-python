# Instructions

## Language rules

- **Conversation with the user:** in the language the user writes in.
- **Code:** identifiers, variables, functions, classes, file names — in English.
- **Code comments:** in English.
- **Git commit messages:** in English, Conventional Commits format (feat:, fix:, docs:, etc.).
- **Documentation, log messages, error messages, CLI output:** in English.

## Style

- Keep code idiomatic and clean.
- Keep changes consistent with the structure, naming and patterns of the
  surrounding code.

## Project rules and skills

These instructions are the image's methodology (`/etc/claude-code/CLAUDE.md`,
read-only, replaced by every image). Project and user rules add to them;
where a project or user rule contradicts these instructions, the more
specific rule wins.

- **AGENTS.md.** Many projects keep their rules in `AGENTS.md` (the
  convention of OpenCode and other agents), which Claude Code does not load
  on its own. At the start of every session, before any other work, check
  the project root for `AGENTS.md`; if it exists and is not already imported
  by the project's `CLAUDE.md` (an `@AGENTS.md` line), read it in full and
  follow it as the project's rules, with the same weight as a project
  `CLAUDE.md`. When you work in a subdirectory that has its own `AGENTS.md`,
  read that one too before changing files there. Parts written for another
  agent (its commands, config files, tool names) apply in spirit: map them to
  the Claude Code equivalent or skip them, and say so when it matters.
- **Skills.** Project skills in `.claude/skills/` are loaded natively.
  Skills the project keeps in OpenCode locations (`.opencode/skills/`,
  `.opencode/skill/`, `.agents/skills/`) are linked by the entrypoint into
  `$CLAUDE_CONFIG_DIR/skills/` as `<project>-<skill>` and work the same way;
  edit them at their source in the project, not through the link.
- **Where rules live.** The user's own rules are in
  `$CLAUDE_CONFIG_DIR/CLAUDE.md` on the state volume, the project's in its
  `CLAUDE.md`, `AGENTS.md` and `.claude/rules/`. When the user asks for a new
  rule or skill, add it to the project — next to the existing ones (to
  `AGENTS.md` if the project uses it) — or to the user level if they ask for
  every project; never to `/etc/claude-code` or `/opt/claude-python`.

## Working process

All project work is plan-driven:

- The plan lives in the temporary file `./tmp/PLAN.md`. For large or complex
  projects the plan may be kept under git control as `docs/PLAN.md` instead.
- When a plan is fully complete, archive it before the next plan takes its
  place: copy it to `./tmp/plan-archive-<YYYYMMDD>.md` (the archiving date;
  append a distinguishing suffix if several plans are archived on the same
  day). Archived plans are reference material and are never edited.
- The plan is written in the language the user writes in (the conversation
  language); this file and the guides stay in English.
- If no plan exists, always propose starting by writing one.
- No mutating actions of any kind may start until the user explicitly confirms
  that the plan is ready and work may begin. Until then only read-only actions
  are allowed: reading and gathering data, locally and on the internet. Local
  experiments that require running project code or downloading large files
  from the network are forbidden too.
- The plan always ends with a mandatory `## Done / Next steps` section listing
  the completed points and what to do next. Update it in every session,
  regularly, before returning to wait for the user's prompt.
- At the start of a session, always check whether a plan exists. If it does,
  ask the user for permission before continuing work on it.

## Documentation

Detailed guides are baked into the image. Read the one that matches the
task before non-trivial work:

- `/opt/claude-python/docs/workspace.md` — where the project,
  the state volume and the tools live.
- `/opt/claude-python/docs/python.md` — the CPython 3.12 policy,
  uv workflows, lint/types/tests, native builds.
- `/opt/claude-python/docs/ortools.md` — OR-Tools install,
  versions, CP-SAT, profiling.
- `/opt/claude-python/docs/troubleshooting.md` — in-container
  failures and fixes.

## Tooling

The image ships a Python development toolchain. Prefer these tools over ad-hoc
alternatives.

- Environments and packages: `uv` (`uv venv`, `uv add`, `uv sync`, `uv run`,
  `uvx`). Never install packages into the system interpreter with `pip`; if a
  script needs an environment, create one with `uv`. Workflows:
  `/opt/claude-python/docs/python.md`.
- Python versions: keep the project on CPython 3.12; a project that needs
  another version declares it in `.python-version` and `uv` downloads it. Do
  not raise the requirement past 3.12 (OR-Tools wheels and the CP-SAT crash,
  see the Python guide).
- Lint and format: `ruff check`, `ruff format`. Types: `mypy`. Tests:
  `pytest`.
- Hooks: `pre-commit`.
- Profiling: `py-spy` (`py-spy top`, `py-spy record -o profile.svg -- python
model.py`), including native OR-Tools calls.
- Search: `rg` (ripgrep), `fd`, `ast-grep` (also available as `sg`) for
  structural search and rewriting.
- JSON/YAML: `jq`, `yq`.
- Forge: `gh` for GitHub, `glab` for GitLab (issues, MRs, pipelines,
  releases); Forgejo through the REST API.
- Shell scripts: `shellcheck`, `shfmt`.
- Native builds: `gcc`/`g++`, `make`, `pkg-config` and the development headers
  (`libssl-dev`, `libffi-dev`, `zlib1g-dev`, `libsqlite3-dev`) are available for
  C extensions.
- Markdown: when the project checks formatting with `prettier`, keep tables
  aligned by hand and do not reformat whole files unless asked.

## OR-Tools

- OR-Tools is a project dependency, not part of the image: add it with
  `uv add ortools` and pin the version in the project. Wheels exist for glibc
  only, which is why the image is Debian-based.
- OR-Tools pins `protobuf<6.34`; do not force a newer protobuf alongside it.
- CP-SAT is CPU- and memory-hungry: give the container enough resources
  (`--cpus`, `--memory`) and tune `num_search_workers` in the solver
  parameters. A multi-worker crash in 9.15.6755 is a known upstream bug
  (google/or-tools#5025); see the troubleshooting guide.
- HiGHS (`uv add highspy`), PuLP and Pyomo are project dependencies too; only
  open-source solvers are supported out of the box (CP-SAT, GLOP, SCIP,
  HiGHS).

## Git and forges

- Commits use `GIT_AUTHOR_*` and `GIT_COMMITTER_*` when they are set. Do not
  change the git identity in the repository or in the global config.
- Forge tokens in the environment (`GH_TOKEN` or `GITHUB_TOKEN`,
  `GITLAB_TOKEN`, `FORGEJO_TOKEN`) authenticate git through the baked-in
  credential helpers (`/usr/local/bin/git-credential-*`, enabled in the global
  gitconfig); each helper answers only for its own host and stays silent
  without its token.
- GitHub: git over HTTPS to github.com authenticates with `GH_TOKEN` (or
  `GITHUB_TOKEN`). Use `gh` for issues, pull requests and releases; it reads
  `GH_TOKEN` from the environment.
- GitLab (optional): when `GITLAB_TOKEN` is set, git over HTTPS to the GitLab
  host (`GITLAB_HOST`, default `https://gitlab.com`) is authenticated by the
  `git-credential-gitlab` helper. Use `glab` for issues, MRs, pipelines and
  releases (it reads `GITLAB_TOKEN` and `GITLAB_HOST`, so a self-hosted
  instance is picked up automatically) or the REST API with the
  `PRIVATE-TOKEN` header.
- Forgejo (optional): when `FORGEJO_TOKEN` and `FORGEJO_URL` are set, git over
  HTTPS/HTTP to that instance is authenticated by the
  `git-credential-forgejo` helper. Use the REST API
  (`<FORGEJO_URL>/api/v1/...`) with the `Authorization: token` header.
- Never print, log or commit `GH_TOKEN`, `GITHUB_TOKEN`, `GITLAB_TOKEN`,
  `FORGEJO_TOKEN` or other credentials.

## Container updates

Claude Code is baked into the image at `/usr/local/bin/claude`; auto-updates
are disabled and it cannot update itself inside the container. Never run
`claude update`, `claude install` or edit the installed binary. Updates are
published by the GitHub Actions workflow, so ask the user to pull a newer
image when a newer Claude Code is needed.

Claude Code settings are the defaults; the user changes them in the TUI
(`/config`, `/permissions`) and they are kept on the state volume.

## Authentication

The user signs in once in the TUI (`/login`, "Claude account with
subscription"): Claude Code prints a link, the user opens it in the host
browser, signs in there and pastes the code back. The login is stored on the
state volume. Alternatives are `CLAUDE_CODE_OAUTH_TOKEN` (from
`claude setup-token`) or `ANTHROPIC_API_KEY` in the environment; an API key
takes precedence over the subscription login and is billed separately.

If the user asks about an environment file, use the `env-setup` skill: copy
the template `/home/claude/.env.example` to `.env` in the working directory
(the project is mounted, so the file lands on the host) and tell the user
which variables to fill in and to add `--env-file .env` to the run command
(the optional launcher finds the file on its own).

## Secrets

Secrets (Claude credentials, forge tokens, a private package index URL) are
passed at runtime through the
environment, or stored on the state volume by `claude` itself. The runtime
env template is baked into the image at `/home/claude/.env.example`. When a
required variable is missing or empty, use the `env-setup` skill to offer the
user a copy of the template. Never write secrets into the repository, print
them in output, commit a `.env` file, or read
`$CLAUDE_CONFIG_DIR/.credentials.json`.

## sudo

Passwordless sudo is available inside this container. Use it only to install
software that is missing for the current task.

Allowed:

- `sudo apt-get update && sudo apt-get install -y --no-install-recommends
<package>` after checking the package name with `apt-cache policy <package>`.
- Temporary build dependencies, removed in the same session.

Not allowed:

- Editing, creating, moving or deleting project files through sudo. Container
  root maps to a subuid on the host and would break project file ownership.
  All project changes go through the normal user.
- Running Claude Code, git, or language tooling as root.
- `apt-get upgrade`, removing base packages, or replacing system runtimes
  (system Python, uv).
- Installing Python packages with sudo: use `uv`, `uvx` or a project virtual
  environment instead.
- Changing `/etc/sudoers*`, `/etc/passwd`, or SSH/GPG configuration.

Rules:

- State the package and the reason before installing, and keep it minimal.
- Runtime installs live in the writable layer and disappear when the container
  exits. If a tool is needed permanently, tell the user so it can be added to
  the image.
- After installing, verify with `command -v <tool>` and the tool's version.
- Never use sudo to work around a permission error inside the project; fix the
  cause or ask the user.
