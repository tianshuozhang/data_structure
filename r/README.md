# dslib (R)

The R member of the five-language, textbook-grade (`408` / 严蔚敏
curriculum) data structure library — teaching-first, read-every-line R6
implementations with zero runtime dependencies.

All shared API contracts, the machine-readable error code mapping, and
the cross-language JSON test matrices live in
[`spec/`](../spec/) (`00-naming.md`, `errors.json`, `containers/`,
`tests/`); the process and rules that govern every language
implementation live in [`docs/开发文档.md`](../docs/开发文档.md) (in
particular §5 R entry, §5.5.2 R rules, and §16 the WP orchestration
manual).

This directory is currently a **scaffold only** (package skeleton, lint
config, CI wiring); no data structure implementations exist yet.
