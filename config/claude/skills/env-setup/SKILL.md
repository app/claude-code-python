---
name: env-setup
description: Offer to copy the runtime .env template when runtime variables such as forge tokens are missing, and explain how to fill it in. Use when a required environment variable is missing or empty, or when git, gh, glab or a private package index fails for lack of a token.
---

# Env setup

Use this skill when a required runtime environment variable is missing or
empty, or when a forge or package index call fails with an authentication
error (for example HTTP 401 from `gh`, `glab`, `git push`, or a private index
rejecting anonymous access).

The image ships a documented runtime env template at
`/home/claude/.env.example`. Values are passed at runtime only
(`--env-file`) and are never baked into the image.

Claude itself needs no variable: the usual login is the TUI's `/login`
(stored on the state volume). `CLAUDE_CODE_OAUTH_TOKEN` (from
`claude setup-token`) is for headless runs; `ANTHROPIC_API_KEY` is billed
separately and takes precedence over the subscription login, so do not
suggest it to a user who works on a subscription.

## Check

List which variables are currently set, without printing their values:

```sh
env | grep -oE '^(ANTHROPIC_API_KEY|CLAUDE_CODE_OAUTH_TOKEN|GH_TOKEN|GITHUB_TOKEN|GITLAB_TOKEN|GITLAB_HOST|FORGEJO_URL|FORGEJO_TOKEN|UV_INDEX_URL)=' || true
```

## Actions

1. List the missing variables in a table with their purpose. The template at
   `/home/claude/.env.example` documents every variable.
2. Offer to copy the template into the working folder (the project directory
   is mounted from the host, so the file ends up on the host):

   ```sh
   cp /home/claude/.env.example .env
   ```

3. Explain that the user fills in the values on the host and restarts the
   container with `--env-file .env` added to the run command (the
   `claude-py` launcher picks up `./.env` on its own).
4. Remind the user:
   - Add `.env` to `.gitignore`; never commit the file.
   - Keep it readable only by the user: `chmod 600 .env`.
   - Never print or echo the values, and never write them into the
     repository or the logs.

## Variables

| Variable                                     | Purpose                                                                                  |
| -------------------------------------------- | ---------------------------------------------------------------------------------------- |
| `CLAUDE_CODE_OAUTH_TOKEN`                    | Long-lived subscription token from `claude setup-token`, for headless runs. Optional.    |
| `ANTHROPIC_API_KEY`                          | Anthropic Console API key, billed per token; wins over the subscription login. Optional. |
| `GH_TOKEN`                                   | GitHub token for git over HTTPS and the `gh` CLI. Optional.                              |
| `GITHUB_TOKEN`                               | GitHub token, used when `GH_TOKEN` is empty. Optional.                                   |
| `GITLAB_TOKEN`                               | GitLab token for git over HTTPS, the `glab` CLI and API calls. Optional.                 |
| `GITLAB_HOST`                                | Self-hosted GitLab host (default `https://gitlab.com`); read by glab natively. Optional. |
| `FORGEJO_URL`                                | Forgejo/Gitea instance URL; required for `FORGEJO_TOKEN`. Optional.                      |
| `FORGEJO_TOKEN`                              | Forgejo/Gitea token for git and the REST API. Optional.                                  |
| `UV_INDEX_URL`                               | Private package index for `uv` (may contain a token in the URL). Optional.               |
| `GIT_AUTHOR_NAME` / `GIT_AUTHOR_EMAIL`       | Author identity for git commits. Optional.                                               |
| `GIT_COMMITTER_NAME` / `GIT_COMMITTER_EMAIL` | Committer identity for git commits. Optional.                                            |
