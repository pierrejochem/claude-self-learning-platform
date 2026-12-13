# Contributing

1. Fork, branch, change.
2. `bash tests/run.sh` must pass; `shellcheck -x -S warning install.sh uninstall.sh bin/clp lib/common.sh tests/run.sh` should be clean.
3. Keep shell code compatible with bash 3.2 (macOS): no associative arrays, no `mapfile`.
4. Agents, skills and stack guidelines must stay generic: no project names, paths or private details.
5. Describe behavior changes in CHANGELOG.md.

New stacks: add `stacks/<id>/stack.yml` and `guidelines.md` (see docs/extending.md) and a detection case in `tests/run.sh`.
