# Security

The platform runs locally. Its network calls go to the git remote only: `install.sh`, `clp update` and the auto-updater. It writes only to `~/.claude/` (including hooks in `settings.json`), the platform checkout, the `clp` link and `.agent/`, `CLAUDE.md` of initialized projects.

**The auto-updater is on by default. Once a day it pulls the tracked branch and runs its installer, so whoever can push to that branch can run code on your machine.** Turn it off with `install.sh --no-auto-update`, or pin a tag with `CLP_REF`.
In projects with `.agent/`, the mistake hooks read `.agent/knowledge/mistakes.md`: titles are added to the session context, and a `guard` regex can stop one matching call per session with the entry's text. Treat that file of an untrusted repository like its `CLAUDE.md`.

Report vulnerabilities privately via GitHub Security Advisories on this repository.
Review `install.sh` before piping it into a shell, or install from a pinned tag (`CLP_REF=v1.3.0`).
