#pragma once
#include <atomic>
#include <string>

extern std::atomic<bool> g_stop;

// Runs a script after the Roblox mock. Returns everything it printed, plus errors.
std::string runScript(const std::string& prelude, const std::string& source, double timeLimit);
// Luau's own type checker. Returns one line per problem.
std::string checkScript(const std::string& source);
