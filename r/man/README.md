# man/ — roxygen2 generated documentation

This directory holds Rd files, which are **generated artifacts** produced
by roxygen2 from the roxygen comment blocks in `R/*.R` — they are **never
hand-edited**.

## Regenerate

```r
devtools::document()   # or: roxygen2::roxygenise()
```

`DESCRIPTION` carries `RoxygenNote` so roxygen2 pins the generator
version; regenerated Rd files should be committed alongside the source
blocks that produced them.

## Current state (scaffold stage)

No data structure implementations exist yet, so `roxygen2::roxygenise()`
would generate no per-topic Rd files here (the `_PACKAGE` sentinel in
`R/dslib-package.R` produces a package-level manual page such as
`dslib-package.Rd` once roxygen2 runs on a machine with R available).

Per-target convention once implementations land (docs/开发文档.md §5.5.2):
each `R/<adt>_class.R` carries roxygen blocks for the class, its methods
(with `@details` documenting clone/deep-copy semantics), and the
generated `man/<topic>.Rd` is its counterpart.
