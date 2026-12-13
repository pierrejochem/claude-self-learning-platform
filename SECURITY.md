# Security

The platform runs locally and makes no network calls except `install.sh` and `clp update` (GitHub). It writes only to `~/.claude/` and to `.agent/`, `CLAUDE.md` of initialized projects.
Report vulnerabilities privately via GitHub Security Advisories on this repository.
Review `install.sh` before piping it into a shell, or install from a pinned tag (`CLP_REF=v1.0.0`).
