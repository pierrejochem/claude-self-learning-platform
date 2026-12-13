---
name: knowledge-review
description: Periodic audit of .agent/knowledge - find stale, duplicate, contradictory or unsupported entries and propose promotions, merges or removals.
---

# Knowledge review

1. Run `clp status` and `clp check`; fix structural findings first.
2. Read every knowledge file. For each entry decide: keep, merge with a duplicate, mark `rejected` (with reason), or upgrade `observation` -> `confirmed` if evidence now exists.
3. Verify claims against the current code and versions. Stale knowledge is worse than none: mark outdated entries instead of leaving them.
4. Look for contradictions between entries and with accepted decisions; list them for the human.
5. Identify candidates for central sharing (generic, evidence from more than one context). List them; do not publish without approval.
6. Summarize: counts before/after, what changed, what needs a human decision. Changes to accepted ADRs go through `.agent/proposals/`.
