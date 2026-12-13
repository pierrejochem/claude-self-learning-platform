# Project knowledge

Lessons that are true for **this repository**. Committed with the code, reviewed like code.

## Entry format
One `##` heading per entry with a prefix and number, followed by `- key: value` lines.

```
## L-0001 - Short title
- status: observation | confirmed | rejected
- date: YYYY-MM-DD
- scope: project | generic
- stack: rust | kotlin | java | typescript | react | python | ...
- confidence: low | medium | high
- evidence: test, benchmark, review, or reproduced failure that supports it
- reuse: when to apply it
- why: technical reason
- caveats: limits and counter-conditions
- approved_by: (name; required when scope: generic and status: confirmed)
- guard: (mistakes.md only, optional) Python regex for the Bash command or edited file path that repeats the error
```

## Files
| File | Content | ID prefix |
|------|---------|-----------|
| observations.md | unverified, one-off findings | O- |
| patterns.md | conventions and solutions that work here | P- |
| mistakes.md | errors and their causes | M- |
| decisions.md | architecture decisions (ADR-style) | D- |
| preferences.md | maintainers' stated preferences | R- |

Mistakes are listed at the start of every session (newest 20, rejected ones left out). The first call of a session that matches a `guard` is stopped with the title and `why`; repeating it passes.

Rules: no secrets, no personal data, no raw chat logs. `confirmed` needs evidence. Validate with `clp check`.
