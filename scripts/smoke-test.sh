#!/usr/bin/env bash
#
# Smoke test a freshly built image on the runner's own architecture.
#
# Assert the image default stays the interactive Claude Code TUI and the
# labels match the resolved versions, check that the native binary starts and
# reports the resolved version, that the Python toolchain answers, that the
# baked methodology (system CLAUDE.md, agent guides, skills) is in place and
# the entrypoint installs the skills, that a project's OpenCode skills are
# linked, and that OR-Tools installs and solves a CP-SAT model. Logging in
# needs an account, so it is not part of the test.
#
# Usage: smoke-test.sh <image-ref>
#
# Run by the Build workflow on one native runner per architecture.

set -euo pipefail

[[ $# -eq 1 ]] || {
  echo "usage: smoke-test.sh <image-ref>" >&2
  exit 2
}
image="$1"
: "${CLAUDE_CODE_VERSION:?CLAUDE_CODE_VERSION is required}"
: "${PYTHON_VERSION:?PYTHON_VERSION is required}"

cd "$(dirname "$0")/.."

# buildx pushes the image but does not load it into the local daemon.
docker pull "$image"

image_cmd="$(docker inspect --format '{{join .Config.Cmd " "}}' "$image")"
if [[ "$image_cmd" != "claude" ]]; then
  echo "Unexpected image default CMD: $image_cmd" >&2
  exit 1
fi
label_python="$(docker inspect --format '{{index .Config.Labels "org.claude-code-python.python"}}' "$image")"
if [[ "$label_python" != "$PYTHON_VERSION" ]]; then
  echo "Python label mismatch: expected $PYTHON_VERSION, got $label_python." >&2
  exit 1
fi

version="$(docker run --rm "$image" claude --version)"
echo "claude --version: $version"
if [[ "$version" != *"$CLAUDE_CODE_VERSION"* ]]; then
  echo "Claude Code version mismatch: expected $CLAUDE_CODE_VERSION." >&2
  exit 1
fi

# The baked toolchain answers without a project; the methodology is in place.
docker run --rm "$image" bash -euo pipefail -c '
  python -V
  uv --version
  ruff --version
  mypy --version
  pytest --version
  yq --version
  ast-grep --version
  py-spy --version
  basedpyright --version
  command -v basedpyright-langserver pyright-langserver >/dev/null
  test -f /etc/claude-code/CLAUDE.md
  for guide in workspace python ortools troubleshooting; do
    test -f "/opt/claude-python/docs/${guide}.md"
  done
  test -f "$CLAUDE_CONFIG_DIR/skills/env-setup/SKILL.md"
  test ! -e "$CLAUDE_CONFIG_DIR/CLAUDE.md"
  echo "toolchain and baked methodology OK"
'

# Project skills in OpenCode locations are linked into the user skills.
project="$(mktemp -d)"
mkdir -p "${project}/.opencode/skills/demo-skill"
printf -- '---\nname: demo-skill\ndescription: smoke test\n---\n' \
  >"${project}/.opencode/skills/demo-skill/SKILL.md"
chmod -R a+rX "$project"
docker run --rm -v "${project}:/home/claude/projects/demo:ro" "$image" \
  bash -euo pipefail -c '
    test "$PWD" = /home/claude/projects/demo
    test -f "$CLAUDE_CONFIG_DIR/skills/demo-demo-skill/SKILL.md"
    echo "OpenCode project skills linked"
  '
rm -rf "$project"

# OR-Tools: install it in a throwaway venv and solve a small CP-SAT model.
# This is the combination the image exists for.
docker run --rm \
  -v "$PWD/scripts/smoke-ortools.py:/tmp/smoke-ortools.py:ro" \
  "$image" bash -euo pipefail -c '
    uv venv -q /tmp/ortools
    uv pip install -q --python /tmp/ortools/bin/python ortools
    /tmp/ortools/bin/python /tmp/smoke-ortools.py
  '
