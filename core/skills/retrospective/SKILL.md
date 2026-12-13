---
name: retrospective
description: Structured retrospective for a feature, incident, bug fix, refactor or milestone; separates facts from hypotheses and feeds /learn.
---

# Retrospective

Review goal, plan, implementation, tests, failures, review findings and the result.

Answer, with evidence (commands, diffs, test output):
- What worked, and why do we think so?
- What failed, and what was the verified cause versus a guess?
- Which risks remain? What was left untested?
- What should be repeated, what avoided?
- Was the estimate or approach off? By how much, and why?

Mark every statement **fact** or **hypothesis**. Do not invent metrics or causal stories.
Then run `/learn` for the lessons that qualify and add any process change as a proposal. Close with `clp status`.
