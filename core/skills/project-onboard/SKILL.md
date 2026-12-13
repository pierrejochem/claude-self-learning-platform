---
name: project-onboard
description: Analyze a repository once and fill its .agent/ profile - stacks, build and test commands, architecture, conventions, risks. Use after `clp init` or when a project changes substantially.
---

# Project onboarding

1. Read `.agent/project.yml`, the project `CLAUDE.md`, README, build files and lockfiles. Do not guess versions; read them.
2. Verify the stacks listed in `project.yml` (`stack:` lines). Correct the file if detection was wrong or incomplete (multi-module and polyglot repos are normal).
3. Find the real commands for build, test, lint and format. Run the fast ones once and note what actually works.
4. Map the architecture: modules, entry points, data flow, external systems, persistence, auth, deployment.
5. Record in `.agent/knowledge/`:
   - `decisions.md`: decisions you can prove from the code or docs (`status: observation` unless documented as accepted)
   - `patterns.md`: conventions the code consistently follows
   - `preferences.md`: only preferences the maintainers wrote down
6. Update `purpose:` in `project.yml` in one sentence.
7. Run `clp check`. Report what you verified, what you could not run, and open questions.

Do not copy secrets, tokens or personal data into `.agent/`.
