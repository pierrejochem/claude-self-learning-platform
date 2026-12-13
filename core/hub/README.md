# Central learning hub

This directory is the platform's shared layer (`~/.claude/learning-hub/`).

| Path | Content | Written by |
|------|---------|------------|
| `shared-patterns/` | abstracted, generic lessons valid across projects | `/cross-project-synthesis`, `/learn` (after approval) |
| `proposals/` | proposed changes to agents, skills, rules | learning analyst; approved by a human |
| `evaluations/` | evidence about whether changes helped | `/agent-evaluation` |
| `stacks/` | managed stack profiles (overwritten on update) | the platform |
| `stacks.d/` | your own stack profiles (never touched) | you (`clp new-stack`) |
| `registry/projects.tsv` | projects registered with `clp init` | `clp` |

Rules: nothing project-specific lives here. Run `clp check-hub` after every change.
