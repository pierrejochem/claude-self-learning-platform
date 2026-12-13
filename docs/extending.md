# Extending the platform

## Add a language or framework
```sh
clp new-stack go           # creates ~/.claude/learning-hub/stacks.d/go/
$EDITOR ~/.claude/learning-hub/stacks.d/go/stack.yml
$EDITOR ~/.claude/learning-hub/stacks.d/go/guidelines.md
clp stacks                 # verify; then clp detect in a Go repo
```
`stack.yml` keys: `id`, `name`, `detect` (file name or glob, repeatable), `detect_contains` (`file|regex`, all must match), `build`, `test`, `lint`, `format` (repeatable). Custom stacks in `stacks.d/` override built-in ones and survive updates. To contribute one upstream, add `stacks/<id>/` in this repository and open a PR (CI validates it).

## Add an agent or skill
Put `core/agents/<name>.md` or `core/skills/<name>/SKILL.md` in the repository, add the name to the lists in `bin/clp` (`doctor`) and `tests/run.sh`, run the tests, open a PR. Users receive it through `clp update`.

## Add a model or tool
Agents declare `tools:` and may declare `model:` in their front matter. Nothing else in the platform depends on a specific model.

## Pin a version
`CLP_REF=v1.0.0 curl -fsSL .../install.sh | bash`
