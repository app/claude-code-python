# check=skip=InvalidDefaultArgInFrom
#
# Claude Code image for Python development, tuned for OR-Tools optimization
# work.
#
# The Claude Code, CPython and yq versions are resolved by the GitHub Actions
# workflow on every run and passed as build args. Do not hardcode versions
# here: versions.json in the repository is the pinned record, and the workflow
# is the source of truth for what gets built.
#
# The base is Debian, not Alpine: OR-Tools publishes manylinux wheels only
# (no musllinux wheel and no source distribution), so a glibc Python is
# mandatory, and so are the manylinux wheels of the rest of the Python
# ecosystem.
#
# Secrets are never baked in. The runtime env template is copied to
# /home/claude/.env.example for the env-setup agent skill.
#
# The versions below are always supplied by the workflow and have no defaults
# in this file; the check directive on the first line silences the FROM lint
# rule for that deliberate choice.
#
# Layers are ordered by ascending update frequency, because CI builds with a
# registry layer cache and an invalidated layer rebuilds everything below it:
# the Python base and the Debian toolchain almost never change; the baked
# methodology, the user and sudoers change on feature edits; the uv tool
# environments carry build-day versions; the yq layer moves occasionally; the
# Claude Code version moves on almost every build, so its layer is last. The
# version LABELs sit at the very end: their values feed the cache keys of
# every layer that follows them.
ARG CLAUDE_CODE_VERSION
ARG PYTHON_VERSION
ARG YQ_VERSION

FROM python:${PYTHON_VERSION}-slim

ARG UID=1000
ARG GID=1000
ARG CLAUDE_CODE_VERSION
ARG PYTHON_VERSION
ARG YQ_VERSION

# Toolchain for a Python developer: GNU userland, git and the forge CLIs,
# search tools, JSON/YAML, the C toolchain and headers needed to build Python
# extensions, and the GNU runtime libraries OR-Tools loads. `passwd` provides
# useradd/groupadd; fd is packaged as fdfind. debconf stays noninteractive.
ARG DEBIAN_FRONTEND=noninteractive
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      bash \
      gawk \
      passwd \
      ca-certificates \
      openssl \
      curl \
      git \
      openssh-client \
      jq \
      ripgrep \
      fd-find \
      tree \
      less \
      file \
      xz-utils \
      zip \
      unzip \
      tzdata \
      procps \
      sudo \
      gh \
      glab \
      shellcheck \
      shfmt \
      build-essential \
      pkg-config \
      libssl-dev \
      libffi-dev \
      zlib1g-dev \
      libsqlite3-dev \
      libstdc++6 \
      libgomp1 \
      libatomic1 \
 && ln -s /usr/bin/fdfind /usr/local/bin/fd \
 && rm -rf /var/lib/apt/lists/*

# Non-root user, the directories the agent writes to, and a git safe.directory
# entry: the mounted project belongs to the host user, which is not necessarily
# the image user.
RUN set -eux; \
    groupadd -g "${GID}" claude; \
    useradd -u "${UID}" -g claude -d /home/claude -m -s /bin/bash claude; \
    mkdir -p /home/claude/projects \
             /home/claude/.claude \
             /home/claude/.cache \
             /home/claude/.config \
             /home/claude/.local/bin \
             /opt/uv/tools \
             /opt/uv/bin; \
    chown -R "${UID}:${GID}" /home/claude /opt/uv; \
    git config --system --add safe.directory '*'

# Passwordless sudo lets the agent install Debian packages for the current
# session, whatever UID the container runs as (run commands pass --user or
# --userns=keep-id:uid=1000,gid=1000). The usage policy lives in
# config/claude/CLAUDE.md.
COPY config/sudoers.d/claude /etc/sudoers.d/claude
RUN chmod 0440 /etc/sudoers.d/claude && visudo -cf /etc/sudoers

# Two volumes back the home directory at runtime: the state volume at
# ~/.claude (CLAUDE_CONFIG_DIR: login, history, settings) and the cache volume
# at ~/.cache (the uv cache, uv-downloaded interpreters, user-installed uv
# tools), so large wheels such as OR-Tools are not downloaded again on every
# run. DISABLE_AUTOUPDATER: the binary is part of the image.
ENV HOME=/home/claude \
    SHELL=/bin/bash \
    PATH=/home/claude/.cache/uv-tools/bin:/home/claude/.local/bin:/opt/uv/bin:/usr/local/bin:/usr/local/sbin:/usr/sbin:/usr/bin:/sbin:/bin \
    CLAUDE_CONFIG_DIR=/home/claude/.claude \
    DISABLE_AUTOUPDATER=1 \
    UV_CACHE_DIR=/home/claude/.cache/uv \
    UV_PYTHON_INSTALL_DIR=/home/claude/.cache/uv-python \
    UV_TOOL_DIR=/home/claude/.cache/uv-tools \
    UV_TOOL_BIN_DIR=/home/claude/.cache/uv-tools/bin \
    UV_LINK_MODE=copy

# Bake the methodology, not the settings. Claude Code settings are not baked:
# every setting is Claude Code's default and lives on the state volume once
# the user changes it. The agent instructions are the system-level CLAUDE.md
# (/etc/claude-code), loaded in every session and replaced by every image;
# user and project CLAUDE.md files and skills add to them. The image's skills
# are refreshed into the state volume by the entrypoint. Secrets are not
# stored here: they are passed at runtime through environment variables or
# stored on the state volume by `claude` itself.
COPY --chown=root:root config/claude/CLAUDE.md /etc/claude-code/CLAUDE.md
COPY --chown=root:root config/claude/docs/ /opt/claude-python/docs/
COPY --chown=root:root config/claude/skills/ /opt/claude-python/skills/
COPY --chown=${UID}:${GID} config/gitconfig /home/claude/.gitconfig
COPY --chown=${UID}:${GID} .env.example /home/claude/.env.example
# The entrypoint and the git credential helpers: each helper answers only for
# its own host and stays silent when its token is not in the environment.
COPY --chown=root:root config/bin/ /usr/local/bin/
RUN chmod 0755 /usr/local/bin/entrypoint.sh \
    /usr/local/bin/git-credential-github \
    /usr/local/bin/git-credential-gitlab \
    /usr/local/bin/git-credential-forgejo \
 && chmod -R a+rX /etc/claude-code /opt/claude-python

# uv is not packaged for Debian trixie (it exists only in testing/unstable), so
# take the current release from PyPI at build time. It owns project
# environments, tool environments and extra Python versions.
RUN set -eux; \
    python -m pip install --no-cache-dir --disable-pip-version-check uv; \
    rm -rf /root/.cache/pip; \
    uv --version; \
    uvx --help >/dev/null

USER ${UID}:${GID}
# Development tooling at the versions published on build day. The tools are
# installed into isolated environments under /opt/uv/tools, with their
# executables in /opt/uv/bin (both writable by the container user, so runtime
# `uv tool` calls work too). The uv cache is removed: it lives outside the
# mounted state volume and would only bloat the image. uv wants an interpreter
# path, and the official image ships the minor binary (python3.12), not a
# per-patch one, so the path is derived from the build arg. basedpyright is a
# drop-in fork of pyright, so pyright-langserver points at its language server
# for Claude Code's pyright LSP plugin.
RUN set -eux; \
    for tool in ruff basedpyright mypy pytest pre-commit py-spy ast-grep-cli; do \
      UV_TOOL_DIR=/opt/uv/tools UV_TOOL_BIN_DIR=/opt/uv/bin \
        uv tool install --python "/usr/local/bin/python${PYTHON_VERSION%.*}" "$tool"; \
    done; \
    [ -x /opt/uv/bin/sg ] || ln -s ast-grep /opt/uv/bin/sg; \
    ln -s basedpyright-langserver /opt/uv/bin/pyright-langserver; \
    UV_TOOL_DIR=/opt/uv/tools UV_TOOL_BIN_DIR=/opt/uv/bin uv tool list; \
    rm -rf /home/claude/.cache/uv

USER 0
# Run commands make the image's user the host user (Podman:
# --userns=keep-id:uid=1000,gid=1000, Docker: --user $(id -u):$(id -g)), so
# files created by the agent keep host ownership. Whatever UID the container
# runs as must therefore be able to write everywhere the agent writes: the
# home directory (the initialization source of both volumes) and the uv tool
# directories are world-writable. The container is a
# single-user trust boundary, so this does not widen the real exposure.
RUN chmod -R a+rwX /home/claude /opt/uv

# yq is not packaged by Debian stable (the `yq` package there is a different
# tool; `yq-go` exists only in backports), so install the upstream static
# binary. Its `checksums` asset lists many algorithms in the order given by
# `checksums_hashes_order`; pick the SHA-256 column from those two files.
RUN set -eux; \
    arch="$(dpkg --print-architecture)"; \
    case "$arch" in \
      amd64) asset="amd64" ;; \
      arm64) asset="arm64" ;; \
      *) echo "Unsupported architecture: $arch" >&2; exit 1 ;; \
    esac; \
    base="https://github.com/mikefarah/yq/releases/download/v${YQ_VERSION}"; \
    file="yq_linux_${asset}"; \
    cd /tmp; \
    curl -fsSL -O "$base/$file"; \
    curl -fsSL -o yq-checksums "$base/checksums"; \
    curl -fsSL -o yq-order "$base/checksums_hashes_order"; \
    idx="$(grep -n '^SHA-256$' yq-order | cut -d: -f1)"; \
    [ -n "$idx" ]; \
    expected="$(grep "^${file} " yq-checksums | awk -v i="$((idx + 1))" '{print $i}')"; \
    [ -n "$expected" ]; \
    echo "$expected  $file" | sha256sum -c -; \
    install -m 0755 "$file" /usr/local/bin/yq; \
    rm -f "$file" yq-checksums yq-order; \
    yq --version

# Claude Code: the native single-file binary for glibc, at the version
# resolved by the workflow. It is published on npm as the platform package
# @anthropic-ai/claude-code-linux-<arch>; the tarball is fetched from the
# registry, verified against the registry's sha512 integrity, and the binary
# goes to /usr/local/bin, outside the state volume. Running it during the
# build catches missing runtime libraries. This layer is last on purpose: the
# version moves on almost every build, so a bump must invalidate nothing
# below it.
RUN set -eux; \
    arch="$(dpkg --print-architecture)"; \
    case "$arch" in \
      amd64) asset="x64" ;; \
      arm64) asset="arm64" ;; \
      *) echo "Unsupported architecture: $arch" >&2; exit 1 ;; \
    esac; \
    pkg="@anthropic-ai/claude-code-linux-${asset}"; \
    meta="$(curl -fsSL "https://registry.npmjs.org/${pkg}/${CLAUDE_CODE_VERSION}")"; \
    tarball="$(printf '%s' "$meta" | jq -r .dist.tarball)"; \
    integrity="$(printf '%s' "$meta" | jq -r .dist.integrity)"; \
    cd /tmp; \
    curl -fsSL -o claude-code.tgz "$tarball"; \
    actual="sha512-$(openssl dgst -sha512 -binary claude-code.tgz | base64 -w0)"; \
    [ "$actual" = "$integrity" ]; \
    tar -xzf claude-code.tgz package/claude; \
    install -m 0755 package/claude /usr/local/bin/claude; \
    rm -rf claude-code.tgz package; \
    DISABLE_AUTOUPDATER=1 claude --version

# Recorded in the image for `docker image inspect` and troubleshooting.
# Kept at the end: the version values are part of the cache key, so placing
# them early would invalidate every layer below on any bump.
LABEL org.claude-code-python.claude-code="${CLAUDE_CODE_VERSION}" \
      org.claude-code-python.python="${PYTHON_VERSION}" \
      org.claude-code-python.yq="${YQ_VERSION}"

USER ${UID}:${GID}
WORKDIR /home/claude/projects

# The default command is the interactive Claude Code TUI, so a plain
# `docker run -it ... image` opens a session with nothing installed on the
# host. Any other command works too, for example the headless mode:
# `docker run ... image claude -p "Explain this repository"`.
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD ["claude"]
