import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { test } from 'node:test';
import { checkChange, decideReview, decideTask, hasSecret, nextState, parseReview, reportFor } from './rules.mjs';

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
  state: { current_task: { id: 'CC-0002', attempt: over.attempt ?? 1 } }, ...context });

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
