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

Current status: the M1 six structures are implemented as R6 classes
(`R/stack_class.R`, `R/seqlist_class.R`, `R/linklist_class.R`,
`R/queue_class.R`, `R/deque_class.R`, `R/doublylinklist_class.R`) with
testthat suites (`tests/testthat/test_*.R`, matrix cases transcribed
one-to-one). The JSON matrix runner and the CRAN submission are in
progress; real progress is tracked in
[`docs/EXECUTION_LEDGER.md`](../docs/EXECUTION_LEDGER.md). Note: R6
objects have reference semantics — deep copies require the `$clone()`
method (per the shared contract).
