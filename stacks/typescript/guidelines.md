# TypeScript guidelines

## Verify
Use the package manager the lockfile indicates (`package-lock.json` npm, `pnpm-lock.yaml` pnpm, `yarn.lock` yarn, `bun.lockb` bun). Run the scripts from `package.json`; always include a type check (`tsc --noEmit`).

## Idioms and pitfalls
- Keep `strict` on; avoid `any` and non-null assertions; validate external data at runtime (zod, valibot, etc.) instead of casting.
- Discriminated unions over boolean flags; exhaustive `switch` with `never` checks.
- ESM/CJS interop and `moduleResolution` settings are a frequent source of build breaks.
- Async: always handle rejected promises; no floating promises; watch race conditions in shared state.
- Node: pin the engine version; check lockfile changes in diffs.

## Review checklist
- [ ] No new `any`, `@ts-ignore` without comment and reason
- [ ] External input validated at the boundary
- [ ] Lockfile consistent with package.json; no unexpected dependency changes
- [ ] Types exported deliberately (public API of libraries)

## Worth recording with /learn
tsconfig/bundler settings that fixed resolution problems, type-level patterns that removed bug classes, flaky async test causes.
