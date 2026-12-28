#!/bin/sh
# Builds the engine for this computer and tests it.
set -e
cmake -S app/src/main/cpp -B build/host -DCMAKE_BUILD_TYPE=Release
cmake --build build/host --target luausandbox -j4
host=build/host/luausandbox
mock=app/src/main/assets/roblox.luau
$host $mock tests/test.luau | diff tests/expected.txt -
test "$($host $mock tests/test.luau check)" = "No type errors."
printf 'while true do end' > build/loop.luau
$host $mock build/loop.luau | grep "took too long"
printf -- '--!strict\nlocal x: number = "a"' > build/bad.luau
$host $mock build/bad.luau check | grep "line 2"
echo "All tests passed."
