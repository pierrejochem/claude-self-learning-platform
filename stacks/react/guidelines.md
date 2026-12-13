# React guidelines

Applies together with the `typescript` stack when the project uses TypeScript.

## Verify
Run lint, type check, unit/component tests and a production build. For UI changes also run the app and look at the result; tests do not prove it looks right.

## Idioms and pitfalls
- Effects: derive values during render; use `useEffect` only for synchronization with external systems; list real dependencies; clean up subscriptions.
- State: keep it minimal and close to where it is used; avoid duplicated or derived state; stable keys in lists.
- Performance: measure before memoizing; avoid creating components inside components.
- Data fetching: handle loading, error and empty states; cancel or ignore stale responses.
- Accessibility: semantic elements, labels, focus management, keyboard use, sufficient contrast.
- Testing: query by role/label (Testing Library), test behavior not implementation.

## Review checklist
- [ ] Hooks follow the rules; effect dependencies correct
- [ ] Loading, error, empty states present
- [ ] Accessible names and keyboard operability
- [ ] No unnecessary re-render fixes without measurement
- [ ] Component API small and typed

## Worth recording with /learn
Effect/dependency bugs and their fixes, state-structure refactors that removed bugs, test patterns for async UI, bundle-size findings with measurements.
