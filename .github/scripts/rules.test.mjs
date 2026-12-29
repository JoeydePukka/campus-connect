import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { test } from 'node:test';
import { checkChange, checksSection, CHECKS, decideReview, decideTask, hasSecret, isGenerated, isLeftover, nextState, parseReview, qualityStatus, readChecks, reportFor } from './rules.mjs';

const task = (header = {}) => {
  const all = { id: 'CC-0002', title: 'Example', status: 'ready', ...header };
  return `---\n${Object.entries(all).map(([k, v]) => `${k}: ${v}`).join('\n')}\n---\n\n## Goal\n\n## In scope\n\n## Out of scope\n\n## Acceptance criteria\n`;
};
const start = (over = {}) => decideTask({ taskText: task(), usedIds: ['CC-0001'], openTaskBranches: [], developerRunning: false, ...over });

test('a new, ready task starts once', () => {
  assert.deepEqual(start(), { action: 'start', id: 'CC-0002', attempt: 1 });
  assert.equal(start({ usedIds: ['CC-0001', 'CC-0002'] }).action, 'ignore');
});
test('drafts, finished tasks and incomplete tasks do not start', () => {
  assert.equal(start({ taskText: task({ status: 'draft' }) }).action, 'ignore');
  assert.equal(start({ taskText: task({ status: 'in_review' }) }).action, 'ignore');
  assert.equal(start({ taskText: 'no header' }).action, 'refuse');
  assert.equal(start({ taskText: task({ id: 'CC-0002; rm' }) }).action, 'refuse');
  assert.equal(start({ taskText: task().replace('## Goal', '') }).action, 'refuse');
});
test('only one task runs at a time', () => {
  assert.equal(start({ openTaskBranches: ['ai/CC-0003'] }).action, 'refuse');
  assert.equal(start({ developerRunning: true }).action, 'refuse');
});
test('the task file in this repository never starts by itself', () => {
  const taskText = readFileSync(new URL('../../.ai-team/tasks/current-task.md', import.meta.url), 'utf8');
  const state = JSON.parse(readFileSync(new URL('../../.ai-team/state/workflow.json', import.meta.url), 'utf8'));
  const decision = start({ taskText, usedIds: [state.current_task.id] });
  if (taskText.includes(`id: ${state.current_task.id}`)) assert.equal(decision.action, 'ignore');
});

const HEAD = 'a'.repeat(40);
const finding = { id: 'F1', severity: 'blocking' };
const body = (over = {}) => `Review:\n\`\`\`json\n${JSON.stringify({
  task_id: 'CC-0002', attempt: 1, reviewed_sha: HEAD, decision: 'changes_requested', findings: [finding], ...over })}\n\`\`\``;
const review = (over = {}, context = {}) => decideReview({
  body: body(over), author: 'owner', reviewers: ['owner'], developerRunning: false,
  pull: { branch: 'ai/CC-0002', head: HEAD, state: 'open', sameRepository: true },
  state: { current_task: { id: 'CC-0002', attempt: over.attempt ?? 1 } }, checks: 'passed', ...context });

test('requested changes start the next attempt', () => {
  assert.deepEqual(review(), { action: 'correct', id: 'CC-0002', attempt: 2 });
});
test('the same review cannot be used twice', () => {
  // Claude's next commit changes the head, so the old review no longer matches.
  const pull = { branch: 'ai/CC-0002', head: 'b'.repeat(40), state: 'open', sameRepository: true };
  assert.equal(review({}, { pull }).action, 'refuse');
});
test('attempts are limited', () => {
  assert.equal(review({ attempt: 2 }).action, 'correct');
  assert.equal(review({ attempt: 3 }).action, 'escalate');
});
test('strangers, bots, forks and other branches are ignored', () => {
  assert.equal(review({}, { author: 'stranger' }).action, 'ignore');
  assert.equal(review({}, { author: 'github-actions[bot]' }).action, 'ignore');
  const pull = { branch: 'ai/CC-0002', head: HEAD, state: 'open', sameRepository: false };
  assert.equal(review({}, { pull }).action, 'ignore');
  assert.equal(review({}, { pull: { ...pull, sameRepository: true, branch: 'feature' } }).action, 'ignore');
  assert.equal(review({}, { pull: { ...pull, sameRepository: true, state: 'closed' } }).action, 'ignore');
});
test('approval never starts work, and contradictions are refused', () => {
  assert.equal(review({ decision: 'approved', findings: [] }).action, 'approved');
  assert.equal(review({ decision: 'approved' }).action, 'refuse');
  assert.equal(review({ findings: [] }).action, 'refuse');
  assert.equal(review({ task_id: 'CC-0009' }).action, 'refuse');
  assert.equal(review({ decision: 'merge' }).action, 'refuse');
  assert.equal(review({ decision: 'escalated' }).action, 'escalate');
  assert.equal(review({}, { developerRunning: true }).action, 'refuse');
  assert.equal(parseReview('looks good, reviewed_sha'), null);
  const plain = JSON.stringify({ reviewed_sha: 'x', decision: 'escalated' }, null, 2);
  for (const body of [plain, `\n${plain}\n`, `Review:\n\`\`\`json\n${plain}\n\`\`\``, `\`\`\`\n${plain}\n\`\`\``]) {
    assert.equal(parseReview(body)?.decision, 'escalated');
  }
  assert.equal(parseReview(`Not a review: ${plain}`), null);
});

const report = { path: reportFor('CC-0002', 1), mode: '100644' };
const change = (files, patch = '') => checkChange({ files: [report, ...files], patch, id: 'CC-0002', attempt: 1 });
test('ordinary changes are published', () => {
  assert.deepEqual(change([{ path: 'lib/app.dart', mode: '100644' }, { path: 'supabase/functions/.env.example', mode: '100644' }]), []);
});
test('protected files, links, secrets and missing reports stop publishing', () => {
  for (const path of ['.github/workflows/x.yml', '.ai-team/state/workflow.json', '.ai-team/tasks/current-task.md', '.claude/settings.json',
    'CLAUDE.md', 'lib/CLAUDE.md', 'AGENTS.md', '.mcp.json', '.gitignore', '.env', 'supabase/functions/.env', 'android/key.properties', 'a.jks']) {
    assert.equal(change([{ path, mode: '100644' }]).length, 1, path);
  }
  assert.equal(change([{ path: 'lib/x', mode: '120000' }]).length, 1);
  assert.equal(change([], `+key = "${'sk-' + 'ant-oat01-' + 'x'.repeat(30)}"`).length, 1);
  assert.equal(checkChange({ files: [], patch: '', id: 'CC-0002', attempt: 1 }).length, 1);
  assert.equal(hasSecret('ordinary text about a task-based-approach'), false);
});

test('approval follows GitHub\'s checks of the exact commit, not the state file', () => {
  const approve = (runs, recorded = 'incomplete') => review({ decision: 'approved', findings: [] }, {
    checks: qualityStatus(runs, HEAD), state: { current_task: { id: 'CC-0002', attempt: 1, checks: recorded } } }).action;
  const run = (over = {}) => ({ head_sha: HEAD, status: 'completed', conclusion: 'success', ...over });

  for (const recorded of ['passed', 'incomplete', 'failed']) assert.equal(approve([run()], recorded), 'approved', recorded);
  assert.equal(approve([run(), run({ conclusion: 'failure' })]), 'approved', 'a newer green run replaces an older failure');

  assert.equal(approve([run({ conclusion: 'failure' }), run()], 'passed'), 'refuse', 'a newer failure counts');
  for (const conclusion of ['failure', 'cancelled', 'skipped', 'timed_out', null]) assert.equal(approve([run({ conclusion })], 'passed'), 'refuse', conclusion);
  assert.equal(approve([run({ status: 'in_progress', conclusion: null })], 'passed'), 'refuse');
  assert.equal(approve([run({ head_sha: 'b'.repeat(40) })], 'passed'), 'refuse', 'another commit');
  for (const runs of [[], null, undefined]) assert.equal(approve(runs, 'passed'), 'refuse');
  assert.equal(review({ decision: 'approved', findings: [] }, { checks: undefined }).action, 'refuse');
});
test('check results from the untrusted job are read strictly', () => {
  const all = CHECKS.map(({ name }) => ({ name, ok: true }));
  assert.equal(readChecks(JSON.stringify(all)).status, 'passed');
  assert.equal(readChecks(JSON.stringify(all.with(3, { name: 'App tests', ok: false }))).status, 'failed');
  for (const text of ['', 'null', '{}', '[]', JSON.stringify(all.slice(1)), JSON.stringify(all.with(0, { name: 'Packages', ok: 'yes' }))]) {
    assert.equal(readChecks(text).status, 'incomplete', text);
  }
  const token = 'sk-' + 'ant-oat01-' + 'x'.repeat(30);
  const section = checksSection(readChecks(JSON.stringify(all.with(3, { name: 'App tests', ok: false, output: '```\n# Forged heading' })
    .with(6, { name: 'Backend tests', ok: false, output: token }))));
  assert.equal(section.match(/```/g).length, 4);
  assert.ok(!section.includes(token));
  assert.ok(isGenerated('lib/l10n/generated/app_localizations_ar.dart') && !isGenerated('lib/main.dart') && !isGenerated('lib/l10n/generated/../x.dart'));
});
test('the prepared supervised test is valid and documentation-only', () => {
  const taskText = readFileSync(new URL('../../.ai-team/tasks/drafts/CC-0002.md', import.meta.url), 'utf8');
  assert.equal(start({ taskText }).action, 'start');
  assert.match(taskText, /^scope: docs$/m);
});
test('a documentation-only task can change only documents', () => {
  const docs = (path) => checkChange({ files: [report, { path, mode: '100644' }], patch: '', id: 'CC-0002', attempt: 1, scope: 'docs' });
  assert.deepEqual(docs('docs/README.md'), []);
  for (const path of ['lib/app.dart', 'README.md', 'docs/run.sh', 'pubspec.yaml']) assert.equal(docs(path).length, 1, path);
  assert.equal(start({ taskText: task({ scope: 'everything' }) }).action, 'refuse');
});

test('only new, empty, known leftover files are removed', () => {
  const file = (over = {}) => isLeftover({ path: 'package.json', tracked: false, regular: true, size: 0, ...over });
  assert.ok(file());
  assert.ok(!file({ size: 2 }), 'has content');
  assert.ok(!file({ tracked: true }), 'emptied by Claude: must be visible in the change');
  assert.ok(!file({ regular: false }), 'a link or folder');
  for (const path of ['docs/package.json', 'lib/empty.dart', '.env', '.gitattributes', 'CLAUDE.md']) assert.ok(!file({ path }), path);
});

test('state records attempts, reviews and finished tasks', () => {
  const previous = { current_task: { id: 'CC-0001', pull_request: 1 }, history: [] };
  const common = { id: 'CC-0002', title: 'T', basedOn: HEAD, blocked: false, now: '2026-01-01T00:00:00Z' };
  const first = nextState({ ...common, previous, previousMerged: true, attempt: 1 });
  assert.equal(first.history[0].status, 'completed');
  const second = nextState({ ...common, previous: first, attempt: 2, pull: 5, reviewed: true, blocked: true });
  assert.equal(second.history.length, 1);
  assert.equal(second.current_task.reports.implementation.length, 2);
  assert.deepEqual(second.current_task.reports.review, ['.ai-team/reports/reviews/CC-0002-attempt-1.json']);
  assert.equal(second.current_task.status, 'escalated');
});

test('workflows: actions are pinned, and code checks never see a secret', () => {
  const folder = new URL('../workflows/', import.meta.url);
  for (const name of readdirSync(folder)) {
    const text = readFileSync(new URL(name, folder), 'utf8');
    for (const [, used] of text.matchAll(/uses:\s*(\S+)/g)) assert.match(used, /@[0-9a-f]{40}$/, `${name}: ${used}`);
    assert.doesNotMatch(text, /pull_request_target|secrets\.ANTHROPIC|anthropic_api_key|openai/i, name);
    if (name !== 'claude-developer.yml') assert.doesNotMatch(text, /secrets\./, name);
  }
});

test('the job with the token runs no project code, and the job that runs project code has no access', () => {
  const text = readFileSync(new URL('../workflows/claude-developer.yml', import.meta.url), 'utf8');
  const job = (name) => new RegExp(`^  ${name}:\\n((?:    .*\\n|\\n)+)`, 'm').exec(text)[1];
  const [implement, verify, publish] = ['implement', 'verify', 'publish'].map(job);

  assert.equal(text.match(/secrets\./g).length, 1);
  assert.match(implement, /claude_code_oauth_token: \$\{\{ secrets\.CLAUDE_CODE_OAUTH_TOKEN \}\}/);
  assert.doesNotMatch(implement, /: write|setup-node|flutter-action|\b(npm|npx|dart) |flutter (pub|test|build|analyze|gen)/);
  assert.match(implement, /--tools "Read,Edit,Write,Glob,Grep"/);
  assert.match(implement, /--permission-mode dontAsk/);
  assert.match(implement, /show_full_output: 'false'/);
  // Git data is gone from the folder before Claude starts, and must still be gone afterwards.
  const [before, after] = implement.split('uses: anthropics/claude-code-action');
  assert.match(before, /mv \.git "\$RUNNER_TEMP\/clean\.git"\n\s+test ! -e \.git/);
  assert.doesNotMatch(implement, /cp .*\.git/);
  assert.match(after, /test ! -e "\$GITHUB_WORKSPACE\/\.git".*\n\s+node "\$RUNNER_TEMP\/trusted\/.*" tidy .*\n\s+git add -A/);
  for (const line of implement.split('\n').filter((l) => /\bnode /.test(l))) assert.match(line, /\$RUNNER_TEMP\/trusted/);
  assert.doesNotMatch(implement, /Bash\(/);

  assert.doesNotMatch(verify, /secrets\.|github\.token|environment:|: write/);
  assert.equal(verify.match(/actions\/checkout/g).length, verify.match(/persist-credentials: false/g).length);
  assert.doesNotMatch(publish, /secrets\.|environment:|setup-node|flutter/);
  for (const line of publish.split('\n').filter((l) => /\brun:/.test(l))) assert.match(line, /run: node trusted\//);
});
