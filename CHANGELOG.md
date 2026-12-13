# Changelog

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
