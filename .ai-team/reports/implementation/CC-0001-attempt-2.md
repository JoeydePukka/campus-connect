---
outcome: done
---

# CC-0001, attempt 2: working automation

> **Superseded by [attempt 3](CC-0001-attempt-3.md)**, which corrects the token boundary described here.

**Result:** the automation is built and switched off. The first real run still has to happen. No application file was changed.

| Question | Answer |
|---|---|
| What is configured? | Three workflows, the scripts behind them with tests, and updated instructions |
| Does subscription sign-in work? | **Officially supported** by Anthropic for GitHub Actions on Pro, Max, Ultra, Team and Enterprise. **Not yet proven here**: only the owner can create the token |
| What setup remains? | [Five short steps](../../AUTOMATION.md#one-time-setup-owner) |
| How does a task start Claude? | Merging a changed `current-task.md` starts the orchestrator, which checks it and starts Claude |
| How do reviews reach Claude? | As one comment with the [review JSON](../../README.md#review-format). `changes_requested` starts the next attempt |
| What prevents loops? | [Eight separate measures](../../AUTOMATION.md#what-prevents-loops) |

## Differences from the brief

1. **The Claude GitHub App is not installed.** Its permissions cannot be reduced, so it conflicts with "minimum necessary". The action accepts a read-only token instead.
2. **Tasks reach `main` through a pull request**, because `main` is protected. One merge starts the work.
3. **A script, not Claude, creates the branch and pull request**, after checking the change.
4. **ChatGPT has to be told when to review.** GitHub cannot start a ChatGPT conversation without the paid API.

## Checks run

| Check | Result |
|---|---|
| Rule tests | 13 of 13 passed |
| Rehearsal with a local Git repository and a stand-in for GitHub | Task started once; tampered change refused; first attempt published; repeat refused; review started attempt 2; old review refused |
| Secret scan of all tracked files | Nothing found |
| Quality checks on GitHub | App and database tests passed. The workflow checker found one syntax mistake in `claude-developer.yml`, now fixed; latest result on the pull request |

## Not verified

- Claude has not run in GitHub Actions, so the token, the tool permissions and the turn limit are untested.
- The orchestrator has not run on GitHub.
- How runs count towards the subscription's limits.
- Whether ChatGPT can open pull requests and comment on this repository.
- The source code of the third-party actions was only partly read (Claude's action), not audited.

## Suggested first run

A small documentation task, watched by the owner. Expect to adjust the permitted tools once.
