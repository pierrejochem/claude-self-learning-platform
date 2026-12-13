# Governance: what the agent may change on its own

| Action | Allowed automatically | Needs human approval |
|--------|:--:|:--:|
| Add `observation` entries to project knowledge | yes | |
| Mark an entry `confirmed` with concrete evidence | yes | |
| Add failed/successful solution records | yes | |
| Write proposals | yes | |
| Promote a lesson to the central hub from one project | | yes (`approved_by`) |
| Mark a hub pattern `confirmed` | with `independent_projects >= 2` | otherwise yes |
| Change agents, skills, global rules | | yes (PR to this repository) |
| Change security policy, permissions, deployment config | | yes |
| Alter accepted architecture decisions | | yes |

Mechanical guards: `clp check` (entry structure, secrets) and `clp check-hub` (privacy leaks, confirmation rules). Run them in CI or as a pre-commit hook:

```sh
# .git/hooks/pre-commit
clp check || exit 1
```
