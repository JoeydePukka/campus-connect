// Decisions for the AI workflow. Pure functions: no network, no files.

export const MAX_ATTEMPTS = 3;
const ID = /^CC-\d{4}$/;
const SHA = /^[0-9a-f]{40}$/;

/** Reads the header between the two `---` lines of a task or report. */
export function parseHeader(text) {
  const match = /^---\r?\n([\s\S]*?)\r?\n---(?:\r?\n|$)/.exec(text);
  if (!match) return null;
  const header = {};
  for (const line of match[1].split(/\r?\n/)) {
    const at = line.indexOf(':');
    if (at > 0) header[line.slice(0, at).trim()] = line.slice(at + 1).trim();
  }
  return header;
}

export const branchFor = (id) => `ai/${id}`;
export const reportFor = (id, attempt) => `.ai-team/reports/implementation/${id}-attempt-${attempt}.md`;
export const reviewFor = (id, attempt) => `.ai-team/reports/reviews/${id}-attempt-${attempt}.json`;

const ignore = (reason) => ({ action: 'ignore', reason });
const refuse = (reason) => ({ action: 'refuse', reason });

/**
 * Should the task file on main start Claude?
 * `usedIds` holds every ID that already has a branch, pull request or record.
 */
export function decideTask({ taskText, usedIds, openTaskBranches, developerRunning }) {
  const task = parseHeader(taskText);
  if (!task) return refuse('The task file has no header.');
  if (!ID.test(task.id ?? '')) return refuse('The task ID must look like CC-0002.');
  if (task.status !== 'ready') return ignore(`${task.id} is "${task.status}", not "ready".`);
  if (usedIds.includes(task.id)) return ignore(`${task.id} was already started. A new task needs a new ID.`);
  if (!task.title) return refuse('The task has no title.');
  if (task.scope && task.scope !== 'docs') return refuse('scope can only be "docs", or left out.');
  for (const section of ['Goal', 'In scope', 'Out of scope', 'Acceptance criteria']) {
    if (!new RegExp(`^## ${section}\\s*$`, 'm').test(taskText)) return refuse(`The task has no "${section}" section.`);
  }
  if (openTaskBranches.length) return refuse(`${openTaskBranches[0]} is still open. Only one task runs at a time.`);
  if (developerRunning) return refuse('Claude is already working on a task.');
  return { action: 'start', id: task.id, attempt: 1 };
}

/** Finds the review JSON in a comment. Returns null when there is none. */
export function parseReview(body) {
  const blocks = [...body.matchAll(/```(?:json)?\s*\n([\s\S]*?)```/g)].map(([, json]) => json);
  // The whole comment may also be the JSON itself, without a code block.
  for (const json of [...blocks, body]) {
    try {
      const review = JSON.parse(json);
      if (review && typeof review === 'object' && 'reviewed_sha' in review) return review;
    } catch {
      // Not the block we are looking for.
    }
  }
  return null;
}

/** GitHub's own result of quality-checks.yml for one exact commit. `runs` is newest first, as GitHub lists them. */
export function qualityStatus(runs, sha) {
  const latest = (Array.isArray(runs) ? runs : []).find((run) => run?.head_sha === sha);
  if (!latest) return 'missing';
  if (latest.status !== 'completed') return 'running';
  return latest.conclusion === 'success' ? 'passed' : 'failed';
}

/** What should a review comment on a pull request lead to? */
export function decideReview({ body, author, reviewers, pull, state, checks, developerRunning }) {
  if (!reviewers.includes(author)) return ignore('The author is not a reviewer.');
  const id = pull.branch.startsWith('ai/') ? pull.branch.slice(3) : '';
  if (!ID.test(id) || !pull.sameRepository) return ignore('This is not a task pull request.');
  if (pull.state !== 'open') return ignore('The pull request is closed.');
  const review = parseReview(body);
  if (!review) return refuse('The review JSON could not be read.');
  if (review.task_id !== id) return refuse(`The review is for ${review.task_id}, but this pull request is ${id}.`);
  if (!SHA.test(review.reviewed_sha)) return refuse('reviewed_sha must be a full 40-character commit.');
  if (review.reviewed_sha !== pull.head) return refuse('The review is for an older commit. Please review the latest one.');
  const attempt = state?.current_task?.attempt;
  if (state?.current_task?.id !== id || !Number.isInteger(attempt)) return refuse('The state file does not match this task.');
  if (review.attempt !== attempt) return refuse(`The review is for attempt ${review.attempt}, but the latest is ${attempt}.`);
  const findings = Array.isArray(review.findings) ? review.findings : [];
  const blocking = findings.filter((finding) => finding?.severity === 'blocking');

  switch (review.decision) {
    case 'approved':
      if (blocking.length) return refuse('An approval cannot contain blocking findings.');
      if (checks !== 'passed') return refuse(`GitHub's quality checks for this commit are not green (${checks ?? 'unknown'}), so it cannot be approved.`);
      return { action: 'approved', id, attempt };
    case 'escalated':
      return { action: 'escalate', id, attempt, reason: 'The reviewer asked for the owner.' };
    case 'changes_requested':
      if (!blocking.length) return refuse('Requested changes need at least one blocking finding.');
      if (attempt >= MAX_ATTEMPTS) return { action: 'escalate', id, attempt, reason: `${MAX_ATTEMPTS} attempts were used.` };
      if (developerRunning) return refuse('Claude is already working. Post the review again afterwards.');
      return { action: 'correct', id, attempt: attempt + 1 };
    default:
      return refuse('decision must be approved, changes_requested or escalated.');
  }
}

const SECRETS = [
  /sk-ant-[A-Za-z0-9_-]{10,}/,
  /\bsk-[A-Za-z0-9_-]{20,}/,
  /\bgh[pousr]_[A-Za-z0-9]{20,}/,
  /github_pat_[A-Za-z0-9_]{20,}/,
  /\beyJ[A-Za-z0-9_-]{20,}\.[A-Za-z0-9_-]{10,}/,
  /\bsb_secret_[A-Za-z0-9_-]{10,}/,
  /\bAKIA[0-9A-Z]{16}\b/,
  /\bAIza[0-9A-Za-z_-]{30,}/,
  /-----BEGIN [A-Z ]*PRIVATE KEY/,
];
export const hasSecret = (text) => SECRETS.some((pattern) => pattern.test(text));

const PROTECTED = [
  /^\.github\//i, /^\.claude\//i, /^\.ai-team\//i,
  /(^|\/)(CLAUDE(\.local)?|AGENTS)\.md$/i,
  /(^|\/)\.(mcp|claude)\.json$/i,
  /(^|\/)\.git(ignore|attributes|modules)$/i,
  /(^|\/)\.env(\.(?!example$)[^/]*)?$/i,
  /\.(jks|keystore|p8|p12|pfx|pem|key|mobileprovision)$/i,
  /(^|\/)key\.properties$/i,
];

/**
 * Checks what Claude wants to publish.
 * `files` has `path` and `mode` (the new Git mode) for every changed file.
 */
export function checkChange({ files, patch, id, attempt, scope, maxFiles = 150, maxBytes = 2_000_000 }) {
  const report = reportFor(id, attempt);
  const problems = [];
  if (!files.some((file) => file.path === report && file.mode === '100644')) problems.push(`The report ${report} is missing.`);
  for (const { path, mode } of files) {
    if (path !== report && PROTECTED.some((rule) => rule.test(path))) problems.push(`${path} is protected.`);
    if (scope === 'docs' && path !== report && !/^docs\/[^/]+\.md$/.test(path)) problems.push(`${path} is outside this documentation-only task.`);
    if (mode === '120000' || mode === '160000') problems.push(`${path} is a link or submodule.`);
  }
  if (files.length > maxFiles) problems.push(`${files.length} files changed; the limit is ${maxFiles}.`);
  if (Buffer.byteLength(patch) > maxBytes) problems.push('The change is too large.');
  if (hasSecret(patch)) problems.push('The change contains something that looks like a secret.');
  return problems;
}

/** Commands the verify job runs. Files they may change are in GENERATED. */
export const CHECKS = [
  { name: 'Packages', command: 'flutter pub get' },
  { name: 'Language files', command: 'flutter gen-l10n' },
  { name: 'Analyzer', command: 'flutter analyze' },
  { name: 'App tests', command: 'flutter test' },
  { name: 'Web build', command: 'flutter build web --release --no-web-resources-cdn --dart-define-from-file=config/fixtures.json' },
  { name: 'Backend packages', command: 'npm ci', folder: 'supabase/tests' },
  { name: 'Backend tests', command: 'npm test', folder: 'supabase/tests' },
];
/** Seen after Claude's first run: empty files in the project root that Claude had not written. */
const LEFTOVERS = ['.gitmodules', '.npmrc', '.yarnrc', '.yarnrc.yml', 'bunfig.toml', 'package-lock.json', 'package.json', 'pnpm-lock.yaml', 'yarn.lock'];
/** A leftover is a new, empty, ordinary file with one of these names. Anything else is judged by checkChange. */
export const isLeftover = ({ path, tracked, regular, size }) => LEFTOVERS.includes(path) && !tracked && regular && size === 0;

export const GENERATED = ['lib/l10n/generated', 'pubspec.lock'];
export const isGenerated = (path) => path === 'pubspec.lock' || /^lib\/l10n\/generated\/[\w-]+\.dart$/.test(path);

/** Reads check results. They come from a job that ran untrusted code, so accept only the expected shape. */
export function readChecks(text) {
  let results;
  try {
    results = JSON.parse(text);
  } catch {
    results = null;
  }
  const list = CHECKS.map(({ name }) => {
    const found = Array.isArray(results) ? results.find((entry) => entry?.name === name) : null;
    const output = typeof found?.output === 'string' ? found.output.slice(-3000) : '';
    return { name, ok: typeof found?.ok === 'boolean' ? found.ok : null, output: hasSecret(output) ? '(hidden)' : output };
  });
  const status = list.some((entry) => entry.ok === null) ? 'incomplete' : list.every((entry) => entry.ok) ? 'passed' : 'failed';
  return { status, list };
}

/** The section a script adds to Claude's report. */
export function checksSection({ list }) {
  const clean = (text) => text.replace(/[^\n\x20-\x7e]/g, '').replaceAll('`', "'");
  const rows = list.map(({ name, ok }) => `| ${name} | ${ok === null ? '**Did not finish**' : ok ? 'Passed' : '**Failed**'} |`);
  const failures = list.filter(({ ok, output }) => ok === false && output)
    .map(({ name, output }) => `\n### ${name}: end of the output\n\n\`\`\`text\n${clean(output)}\n\`\`\`\n`);
  return ['', '## Independent checks', '', 'Added by a script. Run after Claude finished, on a machine without its token.', '',
    '| Check | Result |', '|---|---|', ...rows, ...failures, ''].join('\n');
}

/** The state file to commit with an attempt. */
export function nextState({ previous, previousMerged, id, title, attempt, basedOn, pull, blocked, reviewed, checks, now }) {
  const old = previous.current_task;
  const same = old?.id === id;
  const history = [...previous.history];
  if (old && !same && !history.some((entry) => entry.id === old.id)) {
    history.push({ id: old.id, status: previousMerged ? 'completed' : 'cancelled', pull_request: old.pull_request, recorded_at: now });
  }
  return {
    schema_version: 1,
    current_task: {
      id,
      title,
      status: blocked ? 'escalated' : 'in_review',
      branch: branchFor(id),
      pull_request: pull ?? null,
      based_on_sha: basedOn,
      attempt,
      max_attempts: MAX_ATTEMPTS,
      checks,
      created_at: same ? old.created_at : now,
      updated_at: now,
      reports: {
        implementation: [...(same ? old.reports.implementation : []), reportFor(id, attempt)],
        review: [...(same ? old.reports.review : []), ...(reviewed ? [reviewFor(id, attempt - 1)] : [])],
      },
      escalation: blocked ? { reason: 'Claude could not finish. See the report.', raised_by: 'developer', raised_at: now } : null,
    },
    history,
  };
}
