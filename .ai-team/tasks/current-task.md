---
id: CC-0002
title: Add an index of the project documents
status: ready
scope: docs
---

# CC-0002: Add an index of the project documents

Documentation only. This is also the test described in `.ai-team/SUPERVISED_TEST.md`.

## Goal

A newcomer can find the right project document from one page.

## In scope

- Create `docs/README.md`: a title, one sentence, and a table with one row for every other `.md` file in `docs/`, giving a relative link and a one-line description taken from that file.

## Out of scope

- Every other file, except the implementation report
- Changing, moving or correcting the existing documents. Mention problems in the report instead

## Acceptance criteria

- [ ] `docs/README.md` links to every other `.md` file in `docs/`, and every link works
- [ ] Each description matches its document
- [ ] No other file is changed, apart from the implementation report
