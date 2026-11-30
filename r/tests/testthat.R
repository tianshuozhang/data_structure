# This file is part of the dslib R package testthat wiring.
# It bootstraps the testthat test suite for R CMD check / devtools::test().

library(testthat)
library(dslib)

test_check("dslib")
