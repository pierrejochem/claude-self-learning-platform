# Changelog

## 1.0.0
- Language-agnostic platform: stack profiles for Rust, Kotlin, Java, TypeScript, React, Python; custom stacks via `clp new-stack`.
- Five agents (orchestrator, architect, developer, reviewer, learning-analyst) and six skills (/project-onboard, /learn, /retrospective, /knowledge-review, /cross-project-synthesis, /agent-evaluation).
- `clp` CLI: init, detect, stacks, new-stack, list, status, check, check-hub, doctor, update, uninstall.
- Safe installer: manifest with checksums, never overwrites user-modified files, reversible.
- Governance and privacy checks for the learning stores; CI with smoke tests.
