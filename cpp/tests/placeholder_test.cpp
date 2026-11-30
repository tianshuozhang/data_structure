// dslib tests
//
// WP-003 脚手架占位测试：仅验证 googletest 接入链路（CMake FetchContent
// + gtest_discover_tests + ctest）可用。不含任何 ds:: 实现的测试；
// 各 ADT 的 `<adt>_test.cpp` 由后续 WP 增添，并被 CMake 的
// `file(GLOB tests/*.cpp)` 自动纳入。
#include <gtest/gtest.h>

TEST(Placeholder, AlwaysTrue) { EXPECT_TRUE(true); }
