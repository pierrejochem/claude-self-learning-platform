# Architecture

```
            +-------------------------- Claude Code (execution engine) --------------------------+
            |  agents: orchestrator  architect  developer  reviewer  learning-analyst            |
            |  skills: /project-onboard /learn /retrospective /knowledge-review                  |
            |          /cross-project-synthesis /agent-evaluation                                |
            +---------------------------------------+--------------------------------------------+
                                                    | reads / writes
        +-------------------------------------------+-------------------------------------------+
        |                                           |                                           |
  project A/.agent/                           project B/.agent/                     ~/.claude/learning-hub/
  knowledge, evaluations, proposals           knowledge, evaluations, proposals    shared-patterns (abstracted only)
        |                                           |                              stacks/ + stacks.d/ (profiles)
        +----------- only approved, abstracted lessons flow upward ---------------> registry, proposals
```

## Layers
1. **Execution**: Claude Code with the five agents and seven skills installed under `~/.claude/`.
2. **Project knowledge**: `.agent/` in each repository. Local, versioned, reviewed.
3. **Central hub**: `~/.claude/learning-hub/`. Generic patterns only, plus stack profiles and the project registry.
4. **Stack profiles**: data, not code. A stack is `stack.yml` (detection, commands) + `guidelines.md`. New languages need no change to the core.

## Learning loop
Observe -> Extract -> Store -> Evaluate -> Improve -> Apply (see `core/CLAUDE.learning.md`).

## What this is not
It does not train or fine-tune the model. It is a knowledge and workflow system around Claude Code. Quality gains are only claimed when `/agent-evaluation` shows evidence.

## Installation model
`install.sh` copies agents, skills, hub files and stack profiles into `~/.claude/`, tracks each file by SHA-256 in a manifest, never overwrites files you changed (writes `*.clp-new` instead), maintains one marked block in `~/.claude/CLAUDE.md`, and registers its hooks (`/learn` prompt, mistake reminders, auto-update) in `~/.claude/settings.json`. `uninstall.sh` reverses exactly that.
