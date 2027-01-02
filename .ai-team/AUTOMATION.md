# Automation

**Switched on by the owner on 29 December 2026, and still being tested.** Every run waits for the owner's approval. The [supervised test](SUPERVISED_TEST.md) must pass before it is used for real work (AD-27).

It uses the owner's Claude subscription. There is no Anthropic or OpenAI API billing. An earlier design with a paid OpenAI reviewer job was dropped: ChatGPT reviews in the owner's existing conversation instead.

```
Owner merges a task ──► campus-orchestrator ──► claude-developer
                         (checks, no AI)         1. implement  Claude + token, runs no project code
                               ▲                 2. verify     runs project code, no token
                               │                 3. publish    write access, trusted scripts only
                               │                         │
        review comment ◄── owner asks ChatGPT ◄── pull request ──► quality-checks (no secrets)
```

| Workflow, job | Starts when | Repository access | Secret | Runs project code? |
|---|---|---|---|---|
| `campus-orchestrator` | The task file changes on `main`; a reviewer's comment; by hand | Read, start workflows, comment | None | No |
| `claude-developer`, `implement` | The orchestrator starts it | Read | `CLAUDE_CODE_OAUTH_TOKEN` | **No** |
| `claude-developer`, `verify` | After `implement` | Read | None | Yes |
| `claude-developer`, `publish` | After `verify` | Push branches, pull requests, start checks | None | **No** |
| `quality-checks` | Any push; the publisher | Read | None | Yes |

The rules are in `.github/scripts/rules.mjs`, with tests beside it.

## The token boundary

Anything a project runs, including `flutter pub get`, `npm ci` and tests, can contain someone else's code. So it never runs where the token is.

- **Separate machines.** GitHub gives each job a new one. Only text files pass between them.
- **One step gets the token**, as an input to Anthropic's action. It is in no command line and no other step.
- **Claude has five tools:** read, edit, write, and two kinds of search. No shell, web or plugins. Anything not allowed is denied, including reading outside the project folder, where a process's secrets could be found.
- **Project settings are not loaded**, so a file in the repository cannot add hooks or permissions.
- **Later steps in that job do not trust the folder.** The scripts and the `.git` folder are moved out of the project folder before Claude starts, because Git settings can run commands. The job stops if a `.git` folder is there before or after Claude.
- **Empty leftover files are removed.** After Claude's first run, nine empty files such as `package.json` were in the project root, probably left by the Claude program. A script removes those names only when they are new and empty. All other files stay subject to the publishing rules.
- **The change is checked twice for secrets**, before it is saved and before it is published. Full output is off, because logs are public.
- **Forks get nothing.** The secret belongs to an environment limited to `main`, no workflow uses `pull_request_target`, and comments count only from the reviewer.

**What remains:**

- Anthropic's action and the Claude program must be trusted. The action is pinned; it installs its own dependencies and Claude.
- These limits are enforced by Claude Code, not by a separate sandbox. A flaw in it could expose the token.
- The secret scan recognises known formats, not a disguised token.
- `verify` runs untrusted code, so its results could in theory be forged. The owner and reviewer read the change itself, and `quality-checks` repeats the tests.
- If in doubt: delete the secret, then revoke the token in the Claude account. Deleting the secret alone does not revoke it.

## Who approves and merges

**Checked on GitHub on 29 December 2026:**

| Setting on `main` | State |
|---|---|
| Pull request required | Yes, for everyone, with no exceptions |
| Force pushes and deletion | Blocked |
| Approvals required | **0** |
| Passing checks required | **Not set** |
| People with write access | The owner only |

- **An approval requirement would lock the owner out.** GitHub does not let authors approve their own pull requests, and task pull requests come from the owner's account.
- **GitHub therefore does not enforce "only the owner merges".** It rests on this: Claude has read access only, no script contains a merge step, and the reviewer has no merge role.
- **ChatGPT and a local Claude session that use the owner's GitHub sign-in could technically merge.** GitHub cannot tell them from the owner. Give ChatGPT the smallest access that works, and refuse any merge it proposes.
- **Recommended after the supervised test:** make `flutter`, `backend` and `policy` required checks on `main`.
- If a second person joins, require one approval.

## What prevents loops

1. **Different triggers.** Only the task file on `main` or a reviewer's comment can start Claude. Its reports, commits and state changes are neither.
2. **Claude cannot change the task file.** A change that touches it is not published.
3. **An ID works once.** If it has a branch, a pull request or a record, it is ignored.
4. **A review works once.** It names a commit; Claude's next commit makes it outdated.
5. **Bots are not reviewers.** Comments from the automation are ignored, and GitHub does not start workflows from them either.
6. **One at a time.** A new task is refused while another is open or running.
7. **Three attempts**, then the owner. Each run of Claude is limited to 60 minutes and 150 turns.
8. **An off switch.** Set `AI_TEAM_ENABLED` to anything but `true`.

## Why it is built this way

- **The orchestrator exists** because Claude's action rejects the `push` event. It accepts `workflow_dispatch`. Checked in the action's source at the pinned commit.
- **The Claude GitHub App is not needed.** Anthropic documents that its permissions cannot be reduced on installation, while the action accepts the workflow's own read-only token.

## One-time setup (owner)

**On 29 December 2026:** steps 1, 3 and 4 are done, checked by name on GitHub. Steps 2 and 5 are not.

Only after the pull request that adds this is reviewed and merged. Run commands in PowerShell, in the project folder.

**1. Environment.** GitHub → Settings → Environments → New environment → `ai-developer`.
- Deployment branches: *Selected branches* → `main`.
- **Required reviewers: yourself.** Every run then waits for your click before Claude or the token is used. Leave *Prevent self-review* off.

**2. Pull requests.** Settings → Actions → General → Workflow permissions → *Allow GitHub Actions to create and approve pull requests*. Leave the default permission on *Read*. No workflow here approves anything.

**3. Subscription token.** Opens a browser, then shows the token once. It lasts one year.

```
npx.cmd -y @anthropic-ai/claude-code setup-token
```

**4. Store it.** Paste it when asked. Never put it in a command, file, chat or commit.

```
gh secret set CLAUDE_CODE_OAUTH_TOKEN --env ai-developer -R JoeydePukka/campus-connect
```

**5. Run the [supervised test](SUPERVISED_TEST.md).** It says when to switch the automation on and off.

Do **not** create `ANTHROPIC_API_KEY` or `OPENAI_API_KEY`. An Anthropic key would take priority over the subscription and be billed.

If the reviewer posts from its own account and not the owner's, set the variable `AI_TEAM_REVIEWER` to that account's name.

## The subscription

- Anthropic documents `CLAUDE_CODE_OAUTH_TOKEN` for GitHub Actions on [Pro, Max, Ultra, Team and Enterprise](https://code.claude.com/docs/en/github-actions). It is not offered on Free. **Which plan this owner has was not checked.**
- Runs share the plan with the owner's own Claude work. Anthropic's pages do not say how they count towards limits or whether extra charges are possible. Turn off "extra usage" in the Claude account to rule them out.
- Subscriptions are described as meant for ordinary individual use, and limits may change.

## Could the review become automatic later?

**Not today, and nothing here depends on it.** A ChatGPT conversation does not notice a push. OpenAI documents two features that might help within a paid ChatGPT plan, without an API key. Neither is set up or tested here:

- [Scheduled tasks](https://help.openai.com/en/articles/10291617-scheduled-tasks-in-chatgpt): hourly at most, or started by pull request activity. Not every plan has the second kind.
- [Codex code review](https://learn.chatgpt.com/docs/third-party/github): posts its own reviews on pull requests. It would be a different reviewer from this conversation and does not use our review format.

Adopting either is the owner's decision.

**ChatGPT can post its reviews on GitHub.** Confirmed on 29 December 2026, after the owner installed the ChatGPT Codex Connector app on this repository. Its comments appear under the owner's account. The app also has write access to code and pull requests, so refuse any merge it proposes.


## Architecture ownership and developer questions

**The product owner has delegated technical architecture and implementation decisions to ChatGPT in the existing project conversation. Claude is the implementing developer, not the architecture decision-maker.**

### Do not interrupt the owner for technical decisions

- Do not ask the owner to choose architecture, libraries, folder structures, database design, API contracts, security rules, testing strategy, implementation details, or the next technical task.
- Do not repeatedly ask “should I do this next?”, “what would you like me to do?”, or similar questions after completing a task. Once the assigned task is complete, report the result and follow the approved task queue / orchestration rules.
- Use the repository instructions, accepted task specifications, existing code, project history, and decisions already made in the project as the source of truth. Make reasonable, reversible engineering decisions within those boundaries.
- Do not treat a lack of an immediate owner response as permission to change product scope, weaken security, incur costs, deploy publicly, or perform other high-impact actions.

### If information or a decision is genuinely missing

1. First inspect the repository, task history, existing architecture, tests, migrations, and documentation. Do not ask for information already available there.
2. If the missing point is a technical or architectural decision, open a GitHub issue titled **Architecture decision request: [short subject]**. Include:
   - the precise question and why it blocks safe progress;
   - the relevant files, code, or task;
   - what has already been investigated;
   - two or three viable options, with trade-offs;
   - your recommended option and the reason;
   - whether work can safely continue on independent parts.
3. Label it `architecture-request` and link the issue from the current task / pull request. Do not ask the owner directly in chat, comments, commit messages, or workflow logs.
4. Pause only the work that depends on the unresolved decision. Continue independent, safe work.
5. The owner will bring the GitHub request to ChatGPT for an independent decision. **Do not assume approval until ChatGPT's decision is recorded on GitHub.**
6. After the decision is recorded, follow it and update the task / pull request. If the issue is resolved in the repository, close it with a short summary.

### Product-owner decisions and safety boundaries

- The owner remains the authority on product goals, user-facing scope, spending, external account access, public launch, and other explicit owner-only decisions.
- ChatGPT acts as architect and independent reviewer within the owner's delegation. Claude must not impersonate ChatGPT, pre-approve its own work, or claim that a review has occurred when it has not.
- Never expose credentials, request secrets in GitHub issues, or put tokens, private keys, personal data, or sensitive production information in an issue.
- Never use an architecture-request issue as a substitute for required security review, tests, or exact-commit review.
- When the owner explicitly changes a product requirement, record the change in the appropriate task / decision document and proceed under the normal workflow.

**Default rule: decide and implement within the agreed architecture; escalate genuine unresolved decisions through a GitHub issue for ChatGPT's review; do not burden the owner with routine technical coordination.**
