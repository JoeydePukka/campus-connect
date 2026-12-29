// Connects the rules to GitHub. Runs only from the main branch's copy.
import { execFileSync, spawnSync } from 'node:child_process';
import { appendFileSync, copyFileSync, existsSync, lstatSync, mkdirSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import {
  branchFor, checkChange, CHECKS, checksSection, decideReview, decideTask, GENERATED, hasSecret, isGenerated, isLeftover, nextState, parseHeader,
  parseReview, qualityStatus, readChecks, reportFor, reviewFor,
} from './rules.mjs';

const { GITHUB_REPOSITORY: repo, GITHUB_REPOSITORY_OWNER: owner } = process.env;
const TASK = '.ai-team/tasks/current-task.md';
const STATE = '.ai-team/state/workflow.json';
const run = (command, args, options = {}) =>
  execFileSync(command, args, { encoding: 'utf8', maxBuffer: 64 * 1024 * 1024, ...options });
const api = (path, ...args) => JSON.parse(run('gh', ['api', path, ...args]) || 'null');
const say = (text) => {
  console.log(text);
  if (process.env.GITHUB_STEP_SUMMARY) appendFileSync(process.env.GITHUB_STEP_SUMMARY, `${text}\n`);
};
const comment = (number, body) =>
  run('gh', ['api', `repos/${repo}/issues/${number}/comments`, '--input', '-'], { input: JSON.stringify({ body }) });
const dispatch = (workflow, ref, inputs = {}) =>
  run('gh', ['workflow', 'run', workflow, '-R', repo, '--ref', ref, ...Object.entries(inputs).flatMap(([k, v]) => ['-f', `${k}=${v}`])]);

const reviewers = [owner, process.env.AI_TEAM_REVIEWER].filter(Boolean);
const taskPulls = () =>
  api(`repos/${repo}/pulls?state=all&per_page=100`, '--paginate', '--slurp').flat()
    .filter((pull) => pull.head.ref.startsWith('ai/') && pull.head.repo?.full_name === repo);
const developerRunning = () =>
  ['queued', 'in_progress', 'waiting', 'pending', 'requested'].some(
    (status) => api(`repos/${repo}/actions/workflows/claude-developer.yml/runs?status=${status}&per_page=1`).total_count > 0);

/** Orchestrator: decide what an event means, then start the next step. */
function decide() {
  const event = JSON.parse(readFileSync(process.env.GITHUB_EVENT_PATH, 'utf8'));
  if (process.env.GITHUB_EVENT_NAME === 'issue_comment') return review(event);

  const pulls = taskPulls();
  const branches = api(`repos/${repo}/git/matching-refs/heads/ai/`).map((ref) => ref.ref.replace('refs/heads/ai/', ''));
  const state = JSON.parse(readFileSync(STATE, 'utf8'));
  const decision = decideTask({
    taskText: readFileSync(TASK, 'utf8'),
    usedIds: [...branches, ...pulls.map((pull) => pull.head.ref.slice(3)), state.current_task?.id, ...state.history.map((entry) => entry.id)],
    openTaskBranches: pulls.filter((pull) => pull.state === 'open').map((pull) => pull.head.ref),
    developerRunning: developerRunning(),
  });
  if (decision.action === 'start') {
    dispatch('claude-developer.yml', 'main', { task_id: decision.id, attempt: 1, head_sha: process.env.GITHUB_SHA, comment_id: 0 });
    return say(`Started Claude on ${decision.id}.`);
  }
  say(decision.reason);
  if (decision.action === 'refuse') process.exitCode = 1;
}

function review(event) {
  const number = event.issue.number;
  const pull = api(`repos/${repo}/pulls/${number}`);
  const sameRepository = pull.head.repo?.full_name === repo;
  let state = null;
  if (sameRepository && pull.head.ref.startsWith('ai/')) {
    const file = api(`repos/${repo}/contents/${STATE}?ref=${pull.head.sha}`);
    state = JSON.parse(Buffer.from(file.content, 'base64').toString('utf8'));
  }
  const decision = decideReview({
    body: event.comment.body,
    author: event.comment.user.login,
    reviewers,
    pull: { branch: pull.head.ref, head: pull.head.sha, state: pull.state, sameRepository },
    state,
    checks: qualityStatus(api(`repos/${repo}/actions/workflows/quality-checks.yml/runs?head_sha=${pull.head.sha}&per_page=20`).workflow_runs, pull.head.sha),
    developerRunning: developerRunning(),
  });
  switch (decision.action) {
    case 'correct':
      dispatch('claude-developer.yml', 'main', {
        task_id: decision.id, attempt: decision.attempt, head_sha: pull.head.sha, comment_id: event.comment.id,
      });
      comment(number, `Review received. Claude is starting attempt ${decision.attempt}.`);
      break;
    case 'approved':
      comment(number, `The reviewer approved commit \`${pull.head.sha.slice(0, 7)}\`. Its quality checks are green. @${owner}, merge it to complete ${decision.id}.`);
      break;
    case 'escalate':
      comment(number, `@${owner}, your decision is needed on ${decision.id}. ${decision.reason}`);
      break;
    case 'refuse':
      comment(number, `This review was not used. ${decision.reason}`);
      process.exitCode = 1;
      break;
  }
  say(`${decision.action}. ${decision.reason ?? ''}`);
}

/** Developer: save the review for Claude to read. */
function fetchReview([commentId, file]) {
  const found = api(`repos/${repo}/issues/comments/${commentId}`);
  const review = reviewers.includes(found.user.login) && parseReview(found.body);
  if (!review) throw new Error('The review comment is missing, changed or not from a reviewer.');
  mkdirSync(dirname(file), { recursive: true });
  writeFileSync(file, `${JSON.stringify(review, null, 2)}\n`);
}

/** Developer: refuse to hand over a change that contains a secret. */
function scan([file]) {
  if (hasSecret(readFileSync(file, 'utf8'))) throw new Error('The change contains something that looks like a secret. Nothing was saved.');
}

/** Developer: remove the empty files that the Claude program leaves behind, so they are not mistaken for its work. */
function tidy([folder]) {
  const tracked = new Set(run('git', ['ls-tree', '--name-only', '-z', 'HEAD']).split('\0'));
  for (const path of readdirSync(folder)) {
    const file = lstatSync(join(folder, path));
    if (!isLeftover({ path, tracked: tracked.has(path), regular: file.isFile(), size: file.size })) continue;
    rmSync(join(folder, path));
    say(`Removed an empty leftover file: ${path}`);
  }
}

/** Verifier: apply the change, run every check and keep the results. Runs untrusted code, so it has no secrets. */
function verify([work, patchFile, out]) {
  const git = (...args) => run('git', ['-C', work, ...args]);
  git('apply', '--index', '--binary', resolve(patchFile));
  const before = git('write-tree').trim();
  const results = CHECKS.map(({ name, command, folder = '.' }) => {
    const done = spawnSync(command, { cwd: join(work, folder), shell: true, encoding: 'utf8', timeout: 10 * 60_000, maxBuffer: 64 * 1024 * 1024 });
    const output = `${done.stdout ?? ''}${done.stderr ?? ''}`.trim().split('\n').slice(-40).join('\n');
    say(`${done.status === 0 ? 'Passed' : 'FAILED'}: ${name}`);
    if (done.status !== 0) console.log(output);
    return { name, ok: done.status === 0, output: done.status === 0 ? '' : output };
  });
  git('add', '-A', '--', ...GENERATED);
  mkdirSync(out, { recursive: true });
  writeFileSync(join(out, 'generated.patch'), git('diff', '--binary', '--no-renames', before, git('write-tree').trim()));
  writeFileSync(join(out, 'checks.json'), JSON.stringify(results));
}

/** Publisher: check the change in `work`, then push it and open the pull request. */
function publish([work, patchFile, checksFolder]) {
  const { TASK_ID: id, HEAD_SHA: head, COMMENT_ID: commentId } = process.env;
  const attempt = Number(process.env.ATTEMPT);
  const branch = branchFor(id);
  const git = (...args) => run('git', ['-C', work, ...args]);

  const remote = git('ls-remote', 'origin', `refs/heads/${branch}`).split('\t')[0];
  if (attempt === 1 ? remote : remote !== head) throw new Error(`${branch} changed in the meantime. Nothing was published.`);

  const changed = (...args) => git('diff', '--raw', '--no-renames', '-z', ...args).split('\0').filter(Boolean)
    .reduce((list, part, i) => (i % 2 ? (list.at(-1).path = part) : list.push({ mode: part.split(' ')[1] }), list), []);
  const { title, scope } = parseHeader(readFileSync(join(work, TASK), 'utf8'));
  git('apply', '--index', '--binary', resolve(patchFile));
  let patch = readFileSync(patchFile, 'utf8');
  const problems = [];

  const generatedFile = join(checksFolder, 'generated.patch');
  if (scope !== 'docs' && existsSync(generatedFile) && readFileSync(generatedFile, 'utf8').trim()) {
    const before = git('write-tree').trim();
    git('apply', '--index', '--binary', resolve(generatedFile));
    patch += readFileSync(generatedFile, 'utf8');
    problems.push(...changed(before, git('write-tree').trim()).filter((file) => !isGenerated(file.path)).map((file) => `The checks changed ${file.path}.`));
  }
  problems.push(...checkChange({ files: changed('--cached'), patch, id, attempt, scope }));
  if (problems.length) {
    say(`Nothing was published:\n\n${problems.map((problem) => `- ${problem}`).join('\n')}`);
    process.exitCode = 1;
    return;
  }

  const now = new Date().toISOString();
  const checksFile = join(checksFolder, 'checks.json');
  const checks = readChecks(existsSync(checksFile) ? readFileSync(checksFile, 'utf8') : '');
  const reportFile = join(work, reportFor(id, attempt));
  const report = readFileSync(reportFile, 'utf8');
  appendFileSync(reportFile, checksSection(checks));
  const blocked = parseHeader(report)?.outcome !== 'done';
  const previous = JSON.parse(readFileSync(join(work, STATE), 'utf8'));
  const pulls = api(`repos/${repo}/pulls?state=all&per_page=100`, '--paginate', '--slurp').flat();
  const existing = pulls.find((pull) => pull.head.ref === branch && pull.state === 'open' && pull.head.repo?.full_name === repo);
  const state = nextState({
    previous, id, attempt, blocked, now, title, checks: checks.status, basedOn: head, pull: existing?.number, reviewed: attempt > 1,
    previousMerged: Boolean(pulls.find((pull) => pull.number === previous.current_task?.pull_request)?.merged_at
      ?? pulls.find((pull) => pull.head.ref === previous.current_task?.branch)?.merged_at),
  });
  writeFileSync(join(work, STATE), `${JSON.stringify(state, null, 2)}\n`);
  if (attempt > 1) fetchReview([commentId, join(work, reviewFor(id, attempt - 1))]);

  // Becomes true the moment the owner merges.
  copyFileSync(join(work, TASK), join(work, `.ai-team/tasks/completed/${id}.md`));
  git('add', '--', '.ai-team');
  git('-c', 'user.name=github-actions[bot]', '-c', 'user.email=41898282+github-actions[bot]@users.noreply.github.com',
    'commit', '--no-verify', '-m', `${id}: ${title} (attempt ${attempt})`,
    '-m', 'Co-Authored-By: Claude <noreply@anthropic.com>');
  git('push', 'origin', `HEAD:refs/heads/${branch}`);
  const sha = git('rev-parse', 'HEAD').trim();
  dispatch('quality-checks.yml', branch);

  const link = `https://github.com/${repo}/blob/${sha}/${reportFor(id, attempt)}`;
  const text = [
    blocked ? `**@${owner}, Claude could not finish this task and needs a decision.**` : `Attempt ${attempt} is ready for independent review.`,
    '', `- Report: ${link}`, `- Commit to review: \`${sha}\``, `- Attempt: ${attempt}`,
    `- Independent checks: **${checks.status}**. Details are at the end of the report.`,
    '', `@${owner}, please ask ChatGPT to review this pull request; it does not start by itself. The answer is one ordinary comment in the [review format](https://github.com/${repo}/blob/main/.ai-team/README.md#review-format).`,
  ].join('\n');
  if (existing) comment(existing.number, text);
  else run('gh', ['pr', 'create', '-R', repo, '--base', 'main', '--head', branch, '--title', `${id}: ${title}`, '--body', text]);
  say(`Published ${branch}, attempt ${attempt}.`);
}

/** Quality checks: look for secrets in every tracked file. */
function scanRepository() {
  const hits = run('git', ['ls-files', '-z']).split('\0').filter((file) => file && existsSync(file) && hasSecret(readFileSync(file, 'latin1')));
  if (hits.length) throw new Error(`Possible secrets in: ${hits.join(', ')}`);
}

const [command, ...rest] = process.argv.slice(2);
({ decide, 'fetch-review': fetchReview, scan, tidy, verify, publish, 'scan-repository': scanRepository })[command](rest);
