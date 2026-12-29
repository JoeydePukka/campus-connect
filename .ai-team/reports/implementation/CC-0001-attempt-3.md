---
outcome: done
---

# CC-0001, attempt 3: answers to the independent review

**Result:** all five findings are answered. The automation stays off and **has still never run with Claude**. This is not production-ready until the [supervised test](../../SUPERVISED_TEST.md) passes. No application file was changed.

## Findings

| Finding | Status | Answer |
|---|---|---|
| F1, token | **Fixed** | One job became three. The job with the token runs no installs, builds, tests or shell. Another job, without token or write access, runs the project's code. [Boundary and limits](../../AUTOMATION.md#the-token-boundary) |
| F2, reviewer | **Fixed** | The documents now say each review is started by the owner, with a table of what is automatic. A pull request asks the owner to call the reviewer |
| F3, old design | **Fixed** | `ACTIONS_DESIGN.md` was already removed in attempt 2 on this branch; it still exists on the branch of pull request 1. Attempt 1's report still listed the OpenAI setup and is now marked superseded |
| F4, approvals | **Fixed** | Settings read from GitHub and documented. An approval requirement would lock a single owner out. "Only the owner merges" is **not** enforced by GitHub, and the documents now say so |
| F5, real run | **Prepared, not run** | A documentation-only task and step-by-step test are ready. They need the owner's token |

## Also found while fixing F1

1. Claude could have edited the helper scripts that ran later in its own job. They are now moved out of its reach first.
2. Claude could have planted Git settings that run a command in a later step. That step now uses a clean copy.
3. Nothing stopped a reviewer from approving an attempt with failing tests. Such an approval is now refused.

## Files changed

| Files | For |
|---|---|
| `.github/workflows/claude-developer.yml` | F1 |
| `.github/scripts/ai-team.mjs`, `rules.mjs`, `rules.test.mjs` | F1, F2, F5 |
| `.ai-team/AUTOMATION.md` | F1 to F5 |
| `.ai-team/README.md` | F2, F4 |
| `.ai-team/SECURITY_RULES.md`, `DEVELOPMENT_RULES.md` | F1, F4 |
| `.ai-team/decisions/architecture-decisions.md` | F1, F2, F4 |
| `.ai-team/SUPERVISED_TEST.md`, `tasks/drafts/CC-0002.md` | F5 |
| `.ai-team/reports/`, `state/workflow.json`, `tasks/current-task.md` | F3, records |

## Checks run

| Check | Result |
|---|---|
| Rule tests | 18 of 18 passed. One fails if project commands return to the token job |
| Rehearsal of the cycle, with a stand-in for GitHub | Start, publish, review, correction all worked |
| Attacks in the rehearsal | Refused: changed workflow, repeated attempt, reused review, approval with a failing test, checks job altering app code |
| Planted Git command | Did not run with the clean copy. It did run without it, so the test is meaningful |
| `verify` commands, run for real on Windows with a changed language string | All seven passed: packages, language files, analyzer, app tests, web build, backend packages, backend tests. Only generated language files were passed on |
| Quality checks on GitHub, commit `eb4b061` | `policy`, `backend` and `flutter` passed. Later commits: see the pull request |

## Not verified

- Claude's action has not run, so sign-in, its five-tool limit and the turn limit are untested in practice. They were checked against Anthropic's documentation and the action's source.
- The three workflows have not run together on GitHub.
- The owner's plan, and how runs count towards its limits.
- Whether ChatGPT can be given write access to this repository.

## Remaining risks

- The limits on Claude's tools are enforced by Claude Code itself, not by a separate sandbox.
- Claude no longer sees test results while it works. Mistakes that a test would catch cost one of the three attempts.
- Anyone using the owner's GitHub sign-in, including ChatGPT or a local Claude session, could technically merge.
