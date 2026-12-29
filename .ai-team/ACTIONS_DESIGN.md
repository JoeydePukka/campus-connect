# GitHub Actions design

**Proposed. No workflow file exists yet.** This describes the four planned files in `.github/workflows/`. Creating them is a separate task, after the audit.

## Principle: the agents never hold a key to the repository

An agent reads text that anyone may have influenced, so assume it can be tricked. Each agent runs with read-only access and hands over a file. A separate job, with no AI and no AI key, checks that file and publishes it.

```
Owner starts a task
      │
campus-orchestrator ──► claude-developer:  implement (AI, read-only) ─► publish (no AI)
      ▲                                                                    │ pull request
      │                                                                    ▼
      │◄──────────────────────────────────────────────────────── quality-checks (no secrets)
      │
      └──► ai-reviewer:  review (AI, read-only) ─► record (no AI)
                                                      │
                         corrections, up to the limit ┤
                                                      ▼
                                              Owner merges or decides
```

## The files

### `campus-orchestrator.yml`

| | |
|---|---|
| Responsibility | Checks that automation is on, validates the state and the allowed change of status, counts attempts, starts the next workflow, escalates |
| Triggers | `workflow_dispatch` by the owner; `workflow_run` when quality checks finish |
| Permissions | `contents: read`, `actions: write` (to start workflows), `pull-requests: read` |
| Secrets | None in the deciding job. State updates go through the publishing job below |
| Depends on | State file, the `AI_TEAM_ENABLED` repository variable |
| Boundary | Never checks out pull request code. Ignores runs from forks, from branches not starting `ai/`, or for a commit other than the one it is waiting for |

### `claude-developer.yml`

| Job | Responsibility | Permissions | Environment |
|---|---|---|---|
| `implement` | Runs Claude on the approved task. Uploads a patch and report | `contents: read` | `ai-developer`: Anthropic credential |
| `publish` | Checks the patch, pushes the task branch, opens or updates the pull request | GitHub App token, for this repository only | `ai-publisher`: App key |

Trigger: `workflow_dispatch` from the orchestrator, on `main`. The publishing job refuses a patch that touches protected paths (security rule 8), contains something resembling a secret, or exceeds a size limit. It never runs code from the patch.

### `ai-reviewer.yml`

| Job | Responsibility | Permissions | Environment |
|---|---|---|---|
| `review` | Runs the OpenAI agent in `review` or `plan` mode. Uploads JSON or a draft task | `contents: read`, `pull-requests: read` | `ai-reviewer`: OpenAI credential |
| `record` | Validates the JSON, saves it on the task branch, comments on the pull request | GitHub App token | `ai-publisher`: App key |

Trigger: `workflow_dispatch` from the orchestrator, on `main`. The diff is supplied as text. The pull request's code is never run here.

### `quality-checks.yml`

| Job | Checks |
|---|---|
| `flutter` | Analyzer, tests, web release build |
| `backend` | `npm ci`, database and translation tests on Node 24 or later |
| `policy` | Secret scan, protected paths on `ai/` branches, valid state file, generated language files up to date |

Triggers: `pull_request`, and `push` to `main`. Permissions: `contents: read`. **No secrets, ever**, because this is the only place where pull request code runs. Android builds can be added later as a manual job; iOS needs a macOS runner.

This file is useful without any agent, costs nothing in API fees, and should come first.

## Facts the design relies on

- Events made with the built-in `GITHUB_TOKEN` do not start other workflows, except `workflow_dispatch` and `repository_dispatch`. Pull requests it opens produce runs that wait for approval. A GitHub App token avoids this, hence the App. ([GitHub](https://docs.github.com/en/actions/how-tos/write-workflows/choose-when-workflows-run/trigger-a-workflow))
- GitHub advises against `pull_request_target` and `workflow_run` with untrusted code. The orchestrator uses `workflow_run` only to read a result. ([GitHub](https://docs.github.com/en/actions/reference/security/secure-use))
- Claude's action checks for write access on issue, comment, pull request and `workflow_run` events, but **not** on `workflow_dispatch`. Bots are blocked unless listed in `allowed_bots`. Its documentation says it is not a sandbox. ([Anthropic](https://github.com/anthropics/claude-code-action/blob/main/docs/security.md))
- The Codex action limits triggering to people with write access and removes `sudo` by default. Keep its `read-only` or default strategy, never `unsafe`. ([OpenAI](https://github.com/openai/codex-action))

Still to confirm in a trial: whether Claude's action completes its work with only `contents: read`, and how the Codex action protects its key.

## Candidate actions, pinned

Looked up on 29 December 2026 from each action's own repository. These are the commits behind the named releases, **not a code audit**. Check again before use.

| Action | Release | Commit |
|---|---|---|
| `actions/checkout` | v7.0.1 | `3d3c42e5aac5ba805825da76410c181273ba90b1` |
| `actions/setup-node` | v7.2.0 | `8fccf151e3ba8038c300f83b40c8fd1e94f9c5ce` |
| `actions/upload-artifact` | v7.0.2 | `cf430e030ddbb5b0abf93d22962f4752f3646cd9` |
| `actions/create-github-app-token` | v3.5.0 | `acaece7d8da19e4b5d04e168913c70a76932682e` |
| `subosito/flutter-action` | v2.24.0 | `65e5822761c45b7f5db6a348c78e39e77e3ff2dc` |
| `anthropics/claude-code-action` | v1 (moving tag) | `bbf0250c9672175517039bce8e01e0ec1dfc7b23` |
| `openai/codex-action` | v1.16 | `72a8252ca7bc8723ad872daa57b92783c378dc11` |

## Secrets and settings the owner will create

| Name | Kind | Environment | Purpose |
|---|---|---|---|
| `ANTHROPIC_API_KEY` *or* `CLAUDE_CODE_OAUTH_TOKEN` | Secret | `ai-developer` | Claude |
| `OPENAI_API_KEY` | Secret | `ai-reviewer` | Reviewer |
| `AI_TEAM_APP_PRIVATE_KEY` | Secret | `ai-publisher` | Publishing App |
| `AI_TEAM_APP_ID` | Variable | `ai-publisher` | Publishing App |
| `AI_TEAM_ENABLED` | Repository variable | | Off switch; `false` until activation |

- **Environments** accept runs from `main` only. During the trial, `ai-developer` and `ai-reviewer` also need the owner's approval for each run.
- **GitHub App**: Contents and Pull requests, read and write, on this repository only. Not Workflows, Administration, Secrets or Actions.
- **Ruleset on `main`**: pull request required, quality checks required, one approval, no force pushes or deletion, and no bypass for the App.

An App that can write contents can technically press merge. What stops it is the required approval in the ruleset. The App must therefore never approve pull requests, and no workflow may contain a merge step.

## Limits

One task at a time (a `concurrency` group), three attempts, a time limit on each job, a turn limit for each agent, and a monthly spending cap set with both AI providers. API use is **paid**. Estimate it from one supervised task before allowing more.
