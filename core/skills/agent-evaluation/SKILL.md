---
name: agent-evaluation
description: Measure whether a proposed or applied change to agents, skills or knowledge actually improved results, using concrete before/after evidence.
---

# Agent evaluation

1. Pick the change under evaluation (a proposal, a new skill, a changed rule) and state the hypothesis in one sentence.
2. Define measurable signals before looking at results, for example: tests passing on first run, review blockers per change, repeated mistakes from `mistakes.md`, time or steps to finish a standard task, build/lint failures.
3. Collect before/after evidence from `.agent/evaluations/`, git history, and CI results. Use comparable tasks; note sample size and confounders.
4. Record the result in `.agent/evaluations/successful-solutions.md` or `failed-solutions.md`, and update the proposal (`status: applied` or `rejected`).
5. Be honest about weak evidence: with fewer than a handful of samples say "inconclusive". Do not turn anecdotes into metrics.
6. Recommend keep, revise or revert; the human decides.
