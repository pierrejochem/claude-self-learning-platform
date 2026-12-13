# Rust guidelines

## Verify
`cargo build --all-targets`, `cargo test --all`, `cargo clippy --all-targets -- -D warnings`, `cargo fmt --all -- --check`. In workspaces check which crates and feature flags CI uses (`--workspace`, `--all-features`).

## Idioms and pitfalls
- Prefer typed errors (`thiserror` in libraries, `anyhow` in binaries); avoid `unwrap`/`expect` outside tests and proven invariants.
- Async: never block inside async code; watch lock guards held across `.await`, cancellation safety, unbounded channels.
- `unsafe` needs a documented safety invariant and a test or Miri/loom check where feasible.
- Public API: minimize exposure, mark `#[non_exhaustive]` where evolution is expected, respect semver.
- Dependency hygiene: check features, MSRV, licenses (`cargo deny`), advisories (`cargo audit`).

## Review checklist
- [ ] No panics on user input; errors carry context
- [ ] No blocking calls or held locks across await points
- [ ] `unsafe` blocks justified and minimal
- [ ] Clippy and fmt clean; new dependencies justified
- [ ] Tests cover error paths; benchmarks only with measured numbers

## Worth recording with /learn
Compiler/borrow-checker patterns that fixed a design, feature-flag traps, slow-compile causes, benchmark results with the method used.
