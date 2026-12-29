# Automation

**Built, switched off, and never yet run with Claude.** Uses the owner's Claude subscription. There is no Anthropic or OpenAI API billing.

```
Task pull request merged ──► campus-orchestrator ──► claude-developer
                              (checks, no AI)         1. implement: Claude, read-only
                                    ▲                 2. publish: script, no AI
                                    │                         │
                       review comment by ChatGPT ◄── pull request ──► quality-checks (no secrets)
```

| Workflow | Starts when | Access | Secret |
|---|---|---|---|
| `campus-orchestrator.yml` | `tasks/current-task.md` changes on `main`; a reviewer comments a review; by hand | Read, start workflows, comment | None |
| `claude-developer.yml`, `implement` | The orchestrator starts it | **Read only** | `CLAUDE_CODE_OAUTH_TOKEN` |
| `claude-developer.yml`, `publish` | `implement` succeeded | Push branches, pull requests, start checks | None |
| `quality-checks.yml` | Any push; the publisher | Read | None |

The rules are in `.github/scripts/rules.mjs`, with tests beside it.

## What prevents loops

1. **Different triggers.** Only the task file on `main` or a reviewer's comment can start Claude. Its reports, commits and state changes are neither.
2. **Claude cannot change the task file.** A change that touches it is not published.
3. **An ID works once.** If it has a branch, a pull request or a record, it is ignored.
4. **A review works once.** It names a commit; Claude's next commit makes it outdated.
5. **Bots are not reviewers.** Comments from the automation are ignored, and GitHub does not start workflows from them either.
6. **One at a time.** A new task is refused while another is open or running.
7. **Three attempts**, then the owner. Each run is limited to 60 minutes and 150 turns.
8. **An off switch.** Set `AI_TEAM_ENABLED` to anything but `true`.

## Why it is built this way

- **Two steps instead of one.** Claude's action rejects the `push` event ("Unsupported event type"), so a task file cannot start it directly. The orchestrator starts it with `workflow_dispatch`, which works. Checked in the action's source at the pinned commit.
- **The Claude GitHub App is not needed.** Anthropic documents that its permissions cannot be reduced on installation. The action also accepts the workflow's own token, which here is read-only. This is the smaller grant.
- **Claude cannot push.** It reads text that could contain hidden instructions. Its output is a patch, checked by a script taken from `main`.
- **`main` stays protected.** The publisher could technically merge a pull request, but contains no AI and no merge step.

## One-time setup (owner)

Merge the pull request that adds this first. Run the commands in PowerShell, in the project folder.

**1. Create the environment**, limited to `main`: GitHub → Settings → Environments → New environment → `ai-developer` → Deployment branches → Selected branches → `main`.

**2. Allow the workflow to open pull requests:** Settings → Actions → General → Workflow permissions → *Allow GitHub Actions to create and approve pull requests*.

**3. Create the subscription token.** It opens a browser, then prints the token once. It lasts one year.

```
npx.cmd -y @anthropic-ai/claude-code setup-token
```

**4. Store it.** Paste the token when asked. Never put it in a file, a chat or a commit.

```
gh secret set CLAUDE_CODE_OAUTH_TOKEN --env ai-developer -R JoeydePukka/campus-connect
```

**5. Turn it on.**

```
gh variable set AI_TEAM_ENABLED --body true -R JoeydePukka/campus-connect
```

Do **not** create `ANTHROPIC_API_KEY`: an API key takes priority over the subscription and is billed.

If the reviewer posts from its own account and not the owner's, set the variable `AI_TEAM_REVIEWER` to that account's name.

## Know before turning it on

- **The subscription is shared.** Runs use the same plan as the owner's own Claude work. Anthropic's pages do not say how runs count towards plan limits or whether extra charges are possible, so check "extra usage" in the Claude account settings and keep it off to rule them out.
- **Terms.** Anthropic documents this use of a subscription, describes subscriptions as meant for ordinary individual use, and may change limits.
- **The token is powerful.** Claude can run tests in the job that holds it. Secrets are removed from the commands it runs on a best-effort basis, and changes are scanned, but this is not a perfect wall. Write tasks only from trusted sources. If in doubt, delete the secret and revoke the token in the Claude account.
- **Everything is public**, including tasks, reports and logs.
- **ChatGPT must be able to write to GitHub** for its half of the cycle: open a pull request and post a comment.

## Not yet possible

GitHub cannot start a ChatGPT conversation. After Claude publishes, the owner tells ChatGPT to review. Removing that step would need the paid OpenAI API, which the owner has ruled out.
