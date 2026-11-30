cmake_minimum_required(VERSION 3.15)
project(dslib_cpp VERSION 0.1.0 LANGUAGES CXX)

# C++17（spec §5 C++ 条目）
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

if(MSVC)
  add_compile_options(/W4)
else()
  add_compile_options(-Wall -Wextra -Wpedantic)
endif()

# googletest via FetchContent（spec §5：CMake + FetchContent(googletest)）
include(FetchContent)
FetchContent_Declare(
  googletest
  GIT_REPOSITORY https://github.com/google/googletest.git
  GIT_TAG v1.14.0
)
set(INSTALL_GTEST OFF CACHE BOOL "" FORCE)
set(INSTALL_GMOCK OFF CACHE BOOL "" FORCE)
FetchContent_MakeAvailable(googletest)

enable_testing()

# 头文件目录：header-only 实现将落在 cpp/include/ds/*.hpp（WP-004 起逐个加入）
add_library(dslib_headers INTERFACE)
target_include_directories(dslib_headers INTERFACE ${CMAKE_CURRENT_SOURCE_DIR}/include)

# 占位测试（WP-003 仅脚手架；各 ADT 测试由后续 WP 增添为 <adt>_test.cpp）
file(GLOB DS_TESTS CONFIGURE_DEPENDS ${CMAKE_CURRENT_SOURCE_DIR}/tests/*.cpp)
add_executable(dslib_tests ${DS_TESTS})
target_link_libraries(dslib_tests PRIVATE dslib_headers gtest_main)
include(GoogleTest)
gtest_discover_tests(dslib_tests)

# ── 教学演示程序 examples/（开发文档 §6 教学规范；WP-012）──────────────
# 每 example 一个独立 add_executable；不进 ctest（演示程序无断言语义，gtest_discover_tests 仅针对上方 dslib_tests）。
option(DSLIB_BUILD_EXAMPLES "Build the teaching example programs" ON)
if(DSLIB_BUILD_EXAMPLES)
  foreach(example example_stack example_seqlist example_linklist
                   example_doublylinklist example_queue example_deque)
    add_executable(${example} examples/${example}.cpp)
    target_link_libraries(${example} PRIVATE dslib_headers)
  endforeach()
endif()

# ── 教学基准程序 benchmarks/（开发文档 §7 性能基准规范；WP-012）─────────
# 只用 std::chrono，不引第三方基准库；不进 ctest（只收集不门禁，CSV 供 benchmarks/RESULTS.md 汇总）。
option(DSLIB_BUILD_BENCHMARKS "Build the teaching benchmark programs" ON)
if(DSLIB_BUILD_BENCHMARKS)
  foreach(bench bench_linear bench_queue)
    add_executable(${bench} benchmarks/${bench}.cpp)
    target_link_libraries(${bench} PRIVATE dslib_headers)
  endforeach()
endif()

# 开发者本地工具 target（非 CI 必需）
# format: 依赖源码列表逐文件 clang-format --dry-run --Werror（CI 中直接调 clang-format，见 .github/workflows/cpp.yml）
# tidy:   依赖 clang-tidy 与编译数据库，本脚手架阶段留待实现文件就绪后启用
if(CMAKE_CXX_COMPILER_ID MATCHES "Clang")
  # 可选：enable_testing 已含 ctest 入口，tidy 通过 run-clang-tidy 使用 compile_commands.json
  set(CMAKE_EXPORT_COMPILE_COMMANDS ON)
endif()
