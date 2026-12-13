# Java guidelines

## Verify
Pick the build tool the repository uses (Maven `pom.xml` or Gradle). Check the Java version (toolchain / `maven.compiler.release`) before using newer language features. Prefer the wrapper (`./mvnw`, `./gradlew`) when present.

## Idioms and pitfalls
- Use `Optional` for return values only; validate inputs at boundaries; avoid returning `null` collections.
- Concurrency: prefer `java.util.concurrent`, immutable objects; check virtual-thread compatibility (pinning with `synchronized`) on Java 21+.
- Resource handling with try-with-resources; avoid swallowing `InterruptedException`.
- Spring: constructor injection, transactional boundaries and proxy self-invocation, N+1 queries with JPA, config properties validation.
- Security: parameterized queries, safe deserialization, dependency CVEs (OWASP dependency-check).

## Review checklist
- [ ] Compatible with the project's Java release
- [ ] Transaction and lazy-loading behavior understood
- [ ] No resource leaks; exceptions not swallowed
- [ ] Tests deterministic; no sleeps, no shared mutable static state
- [ ] New dependencies justified and scanned

## Worth recording with /learn
Build-tool and plugin version conflicts, Spring auto-configuration surprises, slow-test causes, migration steps between Java versions.
