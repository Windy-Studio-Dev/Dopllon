# SPDX-License-Identifier: LGPL-3.0-or-later
# Copyright (C) 2026 Windy Studio contributors

cmake_minimum_required(VERSION 3.20)

project(dopllon_core VERSION 0.1.0 LANGUAGES CXX)

option(DOPLLON_BUILD_TESTS "Build the native core test executable" ON)

add_library(dopllon_core SHARED
  src/api.cpp
  src/md5.cpp
  src/minecraft.cpp
  src/process.cpp
)
add_library(Dopllon::Core ALIAS dopllon_core)

target_compile_features(dopllon_core PUBLIC cxx_std_20)
target_compile_definitions(dopllon_core
  PRIVATE DOPLLON_CORE_BUILD
          DOPLLON_CORE_VERSION="${PROJECT_VERSION}")
target_include_directories(dopllon_core
  PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}/include"
  PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src")
target_include_directories(dopllon_core
  SYSTEM PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/third_party")

set_target_properties(dopllon_core PROPERTIES
  CXX_VISIBILITY_PRESET hidden
  VISIBILITY_INLINES_HIDDEN YES
  PREFIX ""
  OUTPUT_NAME dopllon_core
  RUNTIME_OUTPUT_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/bin"
  LIBRARY_OUTPUT_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/bin"
  ARCHIVE_OUTPUT_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/lib"
)

if(MSVC)
  target_compile_options(dopllon_core PRIVATE /W4 /permissive- /utf-8 /MP)
else()
  target_compile_options(dopllon_core PRIVATE -Wall -Wextra -Wpedantic)
endif()

if(DOPLLON_BUILD_TESTS)
  enable_testing()
  add_executable(dopllon_core_tests tests/core_tests.cpp)
  target_compile_features(dopllon_core_tests PRIVATE cxx_std_20)
  target_link_libraries(dopllon_core_tests PRIVATE Dopllon::Core)
  target_include_directories(dopllon_core_tests
    SYSTEM PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/third_party")
  target_compile_definitions(dopllon_core_tests PRIVATE
    DOPLLON_TEST_FIXTURE_DIR="${CMAKE_CURRENT_SOURCE_DIR}/tests/fixtures"
    DOPLLON_TEST_BINARY_DIR="${CMAKE_CURRENT_BINARY_DIR}"
  )
  set_target_properties(dopllon_core_tests PROPERTIES
    RUNTIME_OUTPUT_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/bin"
  )
  if(MSVC)
    target_compile_options(dopllon_core_tests PRIVATE /W4 /permissive- /utf-8 /MP)
  else()
    target_compile_options(dopllon_core_tests PRIVATE -Wall -Wextra -Wpedantic)
  endif()
  add_test(NAME dopllon_core_tests COMMAND dopllon_core_tests)
endif()
