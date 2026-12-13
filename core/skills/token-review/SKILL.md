---
name: token-review
description: Review token use across all projects and propose savings. Use when asked to save tokens, work more efficiently or optimize the Claude Code setup.
---

# Token review

1. Run `clp usage --propose` (add `--days N` to change the 30-day window). Do not read transcripts yourself: that costs the tokens you want to save.
2. For each finding, name one concrete change, what it saves and what it could break.
3. A plugin without visible use may still act through hooks. Check before suggesting to disable it.
4. Ask the user which proposals to apply. Change settings, plugins, MCP servers, skills or instruction files only after that approval.
5. Set the status of each entry in the proposal file to `applied` or `rejected`.
6. Later, compare with a new `clp usage` run. Claim a saving only when the numbers show it.
