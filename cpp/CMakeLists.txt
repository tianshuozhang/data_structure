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

# 开发者本地工具 target（非 CI 必需）
# format: 依赖源码列表逐文件 clang-format --dry-run --Werror（CI 中直接调 clang-format，见 .github/workflows/cpp.yml）
# tidy:   依赖 clang-tidy 与编译数据库，本脚手架阶段留待实现文件就绪后启用
if(CMAKE_CXX_COMPILER_ID MATCHES "Clang")
  # 可选：enable_testing 已含 ctest 入口，tidy 通过 run-clang-tidy 使用 compile_commands.json
  set(CMAKE_EXPORT_COMPILE_COMMANDS ON)
endif()
