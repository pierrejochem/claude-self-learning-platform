# Security

The platform runs locally. Its network calls go to the git remote only: `install.sh`, `clp update` and the auto-updater. It writes only to `~/.claude/` (including hooks in `settings.json`), the platform checkout, the `clp` link and `.agent/`, `CLAUDE.md` of initialized projects.

**The auto-updater is on by default. Once a day it pulls the tracked branch and runs its installer, so whoever can push to that branch can run code on your machine.** Turn it off with `install.sh --no-auto-update`, or pin a tag with `CLP_REF`.
Report vulnerabilities privately via GitHub Security Advisories on this repository.
Review `install.sh` before piping it into a shell, or install from a pinned tag (`CLP_REF=v1.2.0`).
