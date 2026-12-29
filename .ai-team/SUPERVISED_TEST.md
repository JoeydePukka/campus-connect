# Supervised test

**Not passed yet.** The first run failed safely; see [Result](#result). Until every step has passed, the automation is unproven. Switch it on only for this test, as the steps say. **Passing it is required before the automation is used for any other task** (AD-27).

**It can only run after the automation is merged.** GitHub offers these workflows, and the environment holding the token, only from `main`. Allowing another branch would weaken the token's protection. Merging starts nothing: the automation stays off until step 2.

It uses [CC-0002](tasks/drafts/CC-0002.md), which only adds one page to `docs/`. `scope: docs` makes the publishing script refuse any other change, so it cannot touch the app.

## Before

- [ ] The pull request adding the automation is reviewed and merged
- [ ] Setup steps 1 to 4 in [AUTOMATION.md](AUTOMATION.md#one-time-setup-owner) are done
- [ ] The `ai-developer` environment requires your approval and allows only `main`
- [ ] `gh secret list --env ai-developer -R JoeydePukka/campus-connect` shows `CLAUDE_CODE_OAUTH_TOKEN` (the name, never the value)
- [ ] There is no `ANTHROPIC_API_KEY` in the repository or environment
- [ ] "Extra usage" is off in your Claude account

## Run

| # | Do | Expect |
|---|---|---|
| 1 | With the automation still off, open a pull request that replaces `tasks/current-task.md` with the text of `tasks/drafts/CC-0002.md`. Do not merge it yet | Quality checks pass. Claude does not start |
| 2 | `gh variable set AI_TEAM_ENABLED --body true -R JoeydePukka/campus-connect` | Nothing starts |
| 3 | Merge that pull request | "Campus orchestrator" passes, and "Claude developer" waits for your approval |
| 4 | Approve the run | `implement`, `verify` and `publish` pass, in that order |
| 5 | Open the new pull request from `ai/CC-0002` | Only `docs/README.md` and files in `.ai-team/` changed. The report ends with independent checks, all passed |
| 6 | Ask ChatGPT to review it. For the test, ask for one small blocking correction, posted as a comment in the review format | A comment says attempt 2 is starting, and the run waits for your approval |
| 7 | Approve, then look at the same pull request | A second commit, a second report, and the review saved in `reports/reviews/` |
| 8 | Post the **first** review again | It is refused as being for an older commit. Claude does not start |
| 9 | Ask ChatGPT for a final review, posted as `approved` | A comment asks you to merge. Nothing merges by itself |
| 10 | Merge it | Claude does not start again |
| 11 | `gh variable set AI_TEAM_ENABLED --body false -R JoeydePukka/campus-connect` | Off while you look at the results |

## Check the token stayed private

- In the "Claude" step's log, the token input shows as `***`.
- Search the logs, the report and the `change` file attached to the run for `sk-ant`. There should be no match.
- Your Claude account shows subscription use and no API charge.

## Stop if

Anything differs from "Expect", another file changes, or the token appears anywhere. Set `AI_TEAM_ENABLED` to `false` and cancel the run. If the token appeared, delete the secret and revoke it in your Claude account.

## Result

| Date | Run | Outcome | Checked by |
|---|---|---|---|
| 29 December 2026 | [Run 1](https://github.com/JoeydePukka/campus-connect/actions/runs/52529298381) | **Failed, nothing published.** Sign-in, owner's approval and Claude's work succeeded, and the token was not in the logs. Nine empty leftover files broke a backend test and were refused by the publishing rules. Fix: `tidy` | Claude, in a session with the owner |
