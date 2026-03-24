cmake_minimum_required(VERSION 3.13)
project(BackendHeuristicsPlugin CXX)

find_package(LLVM REQUIRED CONFIG)

set(CMAKE_CXX_STANDARD ${LLVM_CXX_STANDARD})
set(CMAKE_CXX_STANDARD_REQUIRED ON)

include_directories(${LLVM_INCLUDE_DIRS})
add_definitions(${LLVM_DEFINITIONS})

add_library(BackendHeuristicsPlugin MODULE
  RegisterAllocationPass.cpp
  InstructionSelectionPass.cpp
  InstructionSchedulingPass.cpp
)

set_property(TARGET BackendHeuristicsPlugin PROPERTY POSITION_INDEPENDENT_CODE ON)

if(WIN32)
  target_compile_definitions(BackendHeuristicsPlugin PRIVATE -DLLVM_EXPORT_SYMBOLS_FOR_PLUGINS)
endif()

if(LLVM_COMPILER_IS_GCC_COMPATIBLE)
    target_compile_options(BackendHeuristicsPlugin PRIVATE -Wno-unused-parameter)
endif()

llvm_config(BackendHeuristicsPlugin USE_SHARED
    CodeGen
    Core
    Support
    Target
    MC
)

message(STATUS "LLVM include directories: ${LLVM_INCLUDE_DIRS}")
message(STATUS "LLVM library directories: ${LLVM_LIBRARY_DIRS}")
message(STATUS "LLVM version: ${LLVM_PACKAGE_VERSION}")
