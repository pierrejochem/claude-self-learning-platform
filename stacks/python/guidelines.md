# Python guidelines

## Verify
Use the project's environment tool (uv, poetry, pip + venv, pipenv). Run tests (`pytest`), linter (`ruff` or flake8), type checker (`mypy`/`pyright`) as configured in `pyproject.toml` or CI.

## Idioms and pitfalls
- Type hints on public functions; validate external data (pydantic or explicit checks).
- Mutable default arguments, late-binding closures, and shadowed builtins are classic bugs.
- Async: do not call blocking I/O in `async def`; manage task lifetimes (TaskGroup).
- Packaging: pin or constrain dependencies; separate dev dependencies; check supported Python versions.
- Security: no `eval`/`pickle` on untrusted data, parameterized SQL, `subprocess` without `shell=True` on user input.

## Review checklist
- [ ] Python version and dependency changes intentional
- [ ] Type check and linter clean
- [ ] Tests isolated (no network or time dependence without fakes)
- [ ] Resources closed (context managers); errors not silently swallowed

## Worth recording with /learn
Dependency resolver conflicts, environment/tooling quirks, slow or flaky test causes, typing patterns that caught real bugs.
