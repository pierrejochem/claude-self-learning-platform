<h1><img src="docs/banner.svg" alt="Claude Self-Learning Platform" width="100%"></h1>

A language-agnostic **learning layer for Claude Code**. It adds specialized agents, skills, per-project knowledge and a privacy-guarded central hub, so Claude gets better at *your* codebases over time while architecture and security rules stay under human control.

> It does not train the model. It builds project knowledge and workflows around Claude Code, and checks mechanically that nothing sensitive leaks between projects.

Supports **Rust, Kotlin, Java, TypeScript, React, Python** out of the box; add any other language with one small profile (`clp new-stack`).

## Install (one line)

```sh
curl -fsSL https://raw.githubusercontent.com/pierrejochem/claude-self-learning-platform/main/install.sh | bash
```

Needs `bash`, and `git` (or `curl` + `tar`). Works on Linux and macOS. Fork? Set `CLP_REPO=youruser/claude-self-learning-platform`. Pin a version with `CLP_REF=v1.3.0`.

## Hooks and updates

- **`/learn` hook:** in projects with `.agent/`, Claude is asked once per session to run `/learn` after substantial work (two files, three edits, an edit plus a failed tool call, or three failed tool calls). Off: `--no-hooks`.
- **Mistake reminders:** entries in `.agent/knowledge/mistakes.md` are listed at session start. An entry with `- guard: <regex>` also stops the first matching command or edit of a session with its note; repeating the call passes. Off: `--no-hooks`.
- **Auto-update:** at session start, at most once a day, in the background. It only installs published commits of the branch you installed from, with a clean tree; a pinned tag stays put. It runs code from the repository unattended (see [SECURITY.md](SECURITY.md)). Off: `--no-auto-update`.
- Running `install.sh` again updates the checkout and the installation.

The hooks need `python3`. Pass options with `curl ... | bash -s -- --no-auto-update`.

## Use

```sh
cd /path/to/any/project
clp init            # detects stacks, creates .agent/, registers the project
claude              # then run /project-onboard
```

| Command in Claude Code | Purpose |
|---|---|
| `/project-onboard` | analyze the repository and fill its profile |
| `/learn` | store evidence-based lessons in the right scope |
| `/retrospective` | structured review of a feature, fix or incident |
| `/knowledge-review` | audit stale, duplicate or unsupported knowledge |
| `/cross-project-synthesis` | derive abstracted patterns from several projects |
| `/agent-evaluation` | measure whether a change really helped |
| `/token-review` | find token sinks across all projects, apply approved savings |

| Shell command | Purpose |
|---|---|
| `clp init [path] [--stack a,b]` | set up a project (auto-detects stacks) |
| `clp status` / `clp check` | knowledge overview / validate entries and scan for secrets |
| `clp usage [--days N] [--propose]` | token use of all projects, from local transcripts |
| `clp check-hub` | privacy scan of the central shared patterns |
| `clp stacks` / `clp new-stack <id>` | list / add language profiles |
| `clp list` / `clp doctor` / `clp update` | registry / health check / upgrade |

## How it works

- **Agents**: orchestrator, architect, developer, reviewer, learning-analyst.
- **Project knowledge** in `.agent/` (committed with the code): observations, patterns, mistakes, decisions, preferences, evaluations, proposals.
- **Central hub** in `~/.claude/learning-hub/`: only abstracted, approved patterns, plus stack profiles and the project registry.
- **Governance**: agents may record observations and propose changes; they may not change rules, agents, skills, security policy or accepted decisions on their own. See [docs/governance.md](docs/governance.md).

More: [architecture](docs/architecture.md) | [extending](docs/extending.md) | [privacy](docs/privacy.md)

## Uninstall

```sh
clp uninstall            # keeps your knowledge
clp uninstall --purge    # also deletes the central hub
```
Files you edited are never deleted. `.agent/` folders in projects are never touched.

## Publish this repository

```sh
git init -b main && git add . && git commit -m "Initial release"
gh repo create claude-self-learning-platform --public --source=. --push
git tag v1.0.0 && git push --tags
```

MIT licensed.
