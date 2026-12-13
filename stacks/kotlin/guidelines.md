# Kotlin guidelines

## Verify
Use the wrapper the repository ships (`./gradlew`, or Maven). Commands listed in the project's `CLAUDE.md` are candidates: check which tasks exist (`./gradlew tasks`) before running linters (detekt, ktlint, spotless).

## Idioms and pitfalls
- Null-safety: avoid `!!`; model absence with types. Be careful at Java interop boundaries (platform types).
- Coroutines: structured concurrency, no `GlobalScope`; choose dispatchers deliberately; never swallow `CancellationException`.
- Prefer immutable data classes and sealed hierarchies for state/results; `when` exhaustive.
- Spring/Kotlin: open classes via the allopen plugin, constructor injection, nullable vs. required config properties.
- Serialization and JPA with data classes need the right plugins (no-arg, jpa).

## Review checklist
- [ ] No `!!` or unchecked casts without justification
- [ ] Coroutine scopes and cancellation handled; no blocking calls on Default/Main dispatcher
- [ ] Tests for failure paths (use runTest for suspend code)
- [ ] Public API stays binary/source compatible where required

## Worth recording with /learn
Gradle/Kotlin compiler version traps, plugin compatibility, coroutine pitfalls found in review, test setup that made async code deterministic.
