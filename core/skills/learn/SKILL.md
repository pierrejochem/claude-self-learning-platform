---
name: learn
description: Extract durable, evidence-based lessons from the current task and store them in the correct scope (project-local, or abstracted central pattern after approval).
---

# Learn

1. Inspect goal, changed files, diff, commands run, test and review results, outcome.
2. Read `.agent/project.yml` and the relevant knowledge files to avoid duplicates; update an existing entry instead of adding a near-copy.
3. Classify every lesson:
   - project-specific -> `.agent/knowledge/<file>.md`
   - generic and safe to share -> draft for `~/.claude/learning-hub/shared-patterns/` (abstracted, see below)
   - uncertain or one-off -> `observations.md` with `status: observation`
4. Write entries in the format from `.agent/knowledge/README.md`. Required fields: status, date, scope, stack, confidence, evidence, reuse.
   Errors (failed commands, user corrections, bugs found by tests or review) go to `mistakes.md`. Add `- guard: <Python regex>` when a Bash command or edited path identifies the error; keep it narrow, a broad guard interrupts good calls.
5. Never mark a lesson `confirmed` without evidence. Never promote from a single project without explicit human approval (`approved_by`).
6. Abstract before sharing: remove project names, paths, URLs, snippets, endpoints, secrets, customer or proprietary details. If that destroys the lesson, keep it local.
7. Record failed approaches and why they failed in `.agent/evaluations/failed-solutions.md`.
8. If a skill, agent or rule should change, add a proposal to `.agent/proposals/pending-improvements.md`; do not edit it yourself.
9. Run `clp check` (and `clp check-hub` if you touched the hub). Report files changed and approvals needed.
