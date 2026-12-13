---
name: cross-project-synthesis
description: Compare knowledge of several registered projects and derive abstracted, generic patterns for the central hub - with privacy checks and human approval.
---

# Cross-project synthesis

Only run this with the human's go-ahead; it reads several projects.

1. `clp list` shows registered projects. Ask which ones to include and which stacks matter.
2. For each project read only `.agent/knowledge/` (never source code unless needed to verify a claim).
3. Find lessons that recur in two or more projects with similar context. Differences in stack, scale or constraints mean it is not transferable - say so.
4. Write each candidate to `~/.claude/learning-hub/shared-patterns/<topic>.md` in hub format: generic wording, `independent_projects: N` (a number, never names), `evidence` described abstractly, applicability and counter-conditions.
5. Remove names, paths, URLs, endpoints, snippets, customer details. Run `clp check-hub`; fix every finding.
6. Status stays `observation` unless `independent_projects >= 2` with real evidence, or the human approves (`approved_by: <name>`).
7. Report what was promoted, what was rejected as non-transferable, and what needs approval.
