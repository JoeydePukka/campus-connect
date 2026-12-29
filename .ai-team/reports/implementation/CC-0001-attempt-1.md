# CC-0001, attempt 1: implementation report

> **Superseded. Do not follow this report.** Its OpenAI reviewer job, `OPENAI_API_KEY`, `ANTHROPIC_API_KEY`, Codex action and custom GitHub App are not part of the system and must not be set up. See [how it works now](../../AUTOMATION.md). Kept as history only.

**Result:** the documents and design are ready for audit. Nothing runs automatically. No existing file was changed.

## 1. What was created

| File | Content |
|---|---|
| `README.md` | Communication contract: roles, steps, states, formats, escalation |
| `PROJECT_CONTEXT.md` | Product, honest current state, open questions |
| `ARCHITECTURE_RULES.md` | Existing architecture, separate from proposals |
| `SECURITY_RULES.md`, `DEVELOPMENT_RULES.md` | Rules for both agents |
| `ACTIONS_DESIGN.md` | Design of the four workflows. **Added beyond the requested list**, so the design has one home |
| `tasks/`, `reports/`, `state/`, `decisions/` | This task as the first entry, the state file, the decision log |

Empty folders hold a `.gitkeep`, because Git does not store empty folders.

## 2. How the protocol works

The reviewer drafts a task, the owner approves it, Claude implements it on its own branch, checks run without secrets, and the reviewer judges one exact commit. Corrections repeat up to three attempts. The owner merges. Disputes and failures go to the owner. Full version: [contract](../../README.md).

## 3. Still to configure (owner)

GitHub App, three environments, the ruleset on `main`, secrets, spending caps, then the workflow files. Details: [design](../../AUTOMATION.md) (replaced in attempt 2).

## 4. Secrets required

`ANTHROPIC_API_KEY` (or `CLAUDE_CODE_OAUTH_TOKEN`), `OPENAI_API_KEY`, `AI_TEAM_APP_PRIVATE_KEY`. None exists yet. Never paste one into a file, issue or chat.

## 5. Permissions

| Part | Repository access | Key |
|---|---|---|
| Claude | Read | Anthropic only |
| Reviewer | Read, including pull requests | OpenAI only |
| Publishing jobs, no AI | Write to branches and pull requests, not workflows or settings | GitHub App only |
| Orchestrator | Read, start workflows | None |
| Quality checks | Read | None |

## 6. Conflicts found in the repository

| Finding | Why it matters | Suggested action |
|---|---|---|
| `main` is not protected, and there are no rulesets | "Agents never merge" is only a written rule today | Add the ruleset **before** any agent gets access |
| All actions are allowed, and SHA pinning is not required | An unpinned action could be introduced | Restrict to the listed actions, require pinning |
| The repository is public, but its GitHub description still says "Private." | Misleading | Correct the description |
| No licence file | Others can read the code but have no clear right to use it | Owner decides |
| No `CLAUDE.md` or `AGENTS.md` | The agents will not find these rules by themselves | Add short pointer files when the workflows are built |
| No automated checks | Nothing verifies a pull request | Build `quality-checks.yml` first |
| Claude also works on the owner's computer, with the owner's GitHub sign-in | That session is not limited by the App's permissions | The ruleset must apply to everyone, administrators included |
| The owner is the only person | GitHub does not let authors approve their own pull requests | Pull requests must be opened by the App, as designed |
| `.claude/launch.json` is tracked | A pull request could change agent settings under `.claude/` | Protected path, security rule 8 |

There were no existing workflows, secrets or environments to conflict with.

## 7. Recommended sequence

1. Independent audit of this pull request, then the owner's decision on AD-16 to AD-19.
2. Protect `main` and restrict actions.
3. `quality-checks.yml` alone. It needs no secrets and has no API cost. Make its checks required.
4. Create the GitHub App and environments. Test publishing with a harmless patch, no AI.
5. The reviewer, reading one real pull request, with the owner approving the run.
6. The developer on one small documentation task, supervised. Measure the cost.
7. The orchestrator, one full supervised cycle, including a forced failure and an escalation.
8. Only then set `AI_TEAM_ENABLED` to `true`.

## Checked, and not checked

Checked: the state file parses, internal links resolve, only files under `.ai-team/` are added, and a scan for keys and personal details finds nothing. Action commits were read from each action's repository.

Not checked: none of the workflow design has been run, the actions' source code was not audited, and running costs are unknown. The Codex action's separate security document was not read.

## Acceptance criteria

All met except the independent audit and the owner's review, which are the next steps.
