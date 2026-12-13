# Shared patterns

Only abstracted lessons. No project names, paths, URLs, snippets, secrets.

Entry format (one `##` heading per entry, then `- key: value` lines):

```
## G-0001 - Short, generic title
- status: observation | confirmed | rejected
- date: YYYY-MM-DD
- confidence: low | medium | high
- stack: rust | kotlin | java | typescript | react | python | any
- independent_projects: 2
- approved_by: (name, required for confirmed when independent_projects < 2)
- evidence: abstract description of how it was verified
- applies_when: conditions
- not_when: counter-conditions
- lesson: the generic rule
```
