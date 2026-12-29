# CC-0001: Prepare the repository for the AI development workflow

**Status:** see [workflow.json](../state/workflow.json) · **Attempt:** 1
**Approved by:** repository owner, 29 December 2026

This first task was carried out by hand, in a session with the owner. No automation was involved.

## Goal

Prepare instructions, a communication contract and a GitHub Actions design, so that two independent AI agents can later work through GitHub.

## In scope

- The `.ai-team/` directory, filled from the project's real requirements and documents
- The communication contract and structured state
- A documented design for four workflow files
- A report, on a dedicated branch with a pull request

## Out of scope

- Application features or changes to application code
- Workflow files that run, paid API calls, secrets, repository settings
- Activating autonomous execution

## Acceptance criteria

- [x] Every requested file and directory exists
- [x] Existing and proposed architecture are clearly separated
- [x] The contract covers creating, receiving, reporting, reviewing, correcting, completing and escalating
- [x] State is valid JSON with ID, status, timestamps, attempts and report references
- [x] The design covers responsibilities, triggers, permissions, dependencies and security boundaries
- [x] No existing file is changed
- [ ] Independent technical audit
- [ ] Owner's infrastructure review and merge
