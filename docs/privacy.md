# Privacy model

- Project knowledge never leaves the repository by itself.
- The hub holds only abstracted lessons. Writing to it requires removing names, paths, URLs, snippets, credentials and customer details.
- `clp check-hub` fails on private paths and secret patterns, and warns when a registered project id appears in a shared pattern.
- Cross-project promotion needs two independent projects or an explicit `approved_by`.
- The platform makes no network calls at runtime. Only `install.sh` and `clp update` use the network (GitHub).
