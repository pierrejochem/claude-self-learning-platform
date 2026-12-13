# Changelog

## 1.3.0
- Recorded mistakes are listed at session start; an optional `guard` regex stops the first matching command or edit of a session.
- New global rule: record a mistake as soon as its cause is known.
- The `/learn` hook also asks after three failed tool calls, even without edits.
- `clp check` reports invalid guard regexes.

## 1.2.0
- `clp usage` and `/token-review`: token use across all projects, with proposals that need approval.
- The `/learn` hook asks only after substantial work, to save the extra turn in small sessions.

## 1.1.1
- Pinning a release older than 1.1.0 works again (`CLP_REF=v1.0.0`).
- The auto-updater also sees untracked and ignored files hidden by git settings.
- Commits on a detached HEAD are kept on a `clp-backup-*` branch.
- `--no-pull` works for the one-line installer.

## 1.1.0
- Stop hook: asks for `/learn` once per session after project files changed (projects with `.agent/`).
- Daily background auto-update; re-running `install.sh` pulls the checkout first.
- Installer choices are remembered (`--no-hooks`, `--no-auto-update`, `--no-claude-md`, `--no-link`).
- Fix: a second run of the one-line installer left a detached HEAD, so `clp update` failed.

## 1.0.0
- Language-agnostic platform: stack profiles for Rust, Kotlin, Java, TypeScript, React, Python; custom stacks via `clp new-stack`.
- Five agents (orchestrator, architect, developer, reviewer, learning-analyst) and six skills (/project-onboard, /learn, /retrospective, /knowledge-review, /cross-project-synthesis, /agent-evaluation).
- `clp` CLI: init, detect, stacks, new-stack, list, status, check, check-hub, doctor, update, uninstall.
- Safe installer: manifest with checksums, never overwrites user-modified files, reversible.
- Governance and privacy checks for the learning stores; CI with smoke tests.
