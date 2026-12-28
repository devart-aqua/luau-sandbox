cmake_minimum_required(VERSION 3.18)
project(luausandbox CXX C)
set(CMAKE_CXX_STANDARD 17)

set(LUAU_BUILD_CLI OFF CACHE BOOL "" FORCE)
set(LUAU_BUILD_TESTS OFF CACHE BOOL "" FORCE)

# Official Luau 0.751, downloaded while building. The app itself needs no network.
include(FetchContent)
FetchContent_Declare(luau
    GIT_REPOSITORY https://github.com/luau-lang/luau.git
    GIT_TAG 658989e5a686c2983fc47bbf28c20a4733aef232)
FetchContent_MakeAvailable(luau)

if(ANDROID)
    add_library(luausandbox SHARED jni.cpp runner.cpp)
else()
    add_executable(luausandbox ../../../../tests/host.cpp runner.cpp)
    target_include_directories(luausandbox PRIVATE ${CMAKE_CURRENT_SOURCE_DIR})
endif()
target_link_libraries(luausandbox PRIVATE Luau.VM Luau.Compiler Luau.Analysis)
