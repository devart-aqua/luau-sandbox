#include "runner.h"

#include "Luau/BuiltinDefinitions.h"
#include "Luau/ConfigResolver.h"
#include "Luau/FileResolver.h"
#include "Luau/Frontend.h"
#include "lua.h"
#include "luacode.h"
#include "lualib.h"

#include <chrono>
#include <cstdlib>

std::atomic<bool> g_stop{false};

namespace
{
constexpr size_t kMaxOutput = 200000;
constexpr size_t kMaxMemory = 128 * 1024 * 1024;

struct Context
{
    std::string out;
    std::chrono::steady_clock::time_point deadline;
    size_t memory = 0;
};

void append(Context& c, const std::string& s)
{
    if (c.out.size() < kMaxOutput)
        c.out += s.substr(0, kMaxOutput - c.out.size());
}

void* alloc(void* ud, void* ptr, size_t osize, size_t nsize)
{
    Context& c = *static_cast<Context*>(ud);
    if (nsize == 0)
    {
        c.memory -= osize;
        free(ptr);
        return nullptr;
    }
    if (nsize > osize && c.memory + (nsize - osize) > kMaxMemory)
        return nullptr;
    void* result = realloc(ptr, nsize);
    if (result)
        c.memory = c.memory - osize + nsize;
    return result;
}

void interrupt(lua_State* L, int gc)
{
    if (gc >= 0)
        return;
    Context& c = *static_cast<Context*>(lua_callbacks(L)->userdata);
    const char* reason = nullptr;
    if (g_stop)
        reason = "stopped";
    else if (std::chrono::steady_clock::now() > c.deadline)
        reason = "script took too long (is there a loop without task.wait?)";
    if (reason)
    {
        lua_pushstring(L, reason);
        lua_error(L);
    }
}

int write(lua_State* L, const char* prefix)
{
    Context& c = *static_cast<Context*>(lua_callbacks(L)->userdata);
    std::string line = prefix;
    int n = lua_gettop(L);
    for (int i = 1; i <= n; i++)
    {
        size_t len = 0;
        const char* s = luaL_tolstring(L, i, &len);
        if (i > 1)
            line += ' ';
        line.append(s, len);
        lua_pop(L, 1);
    }
    append(c, line + "\n");
    return 0;
}

int print(lua_State* L)
{
    return write(L, "");
}

int warn(lua_State* L)
{
    return write(L, "warning: ");
}

// compile(source, name) -> function, or nil and the error
bool load(lua_State* L, const char* source, size_t length, const char* name)
{
    size_t size = 0;
    char* bytecode = luau_compile(source, length, nullptr, &size);
    int status = luau_load(L, name, bytecode, size, 0);
    free(bytecode);
    return status == 0;
}

// Used by the mock for ModuleScript.Source
int loadstring(lua_State* L)
{
    size_t length = 0;
    const char* source = luaL_checklstring(L, 1, &length);
    lua_setsafeenv(L, LUA_ENVIRONINDEX, false);
    if (load(L, source, length, luaL_optstring(L, 2, "=ModuleScript")))
        return 1;
    lua_pushnil(L);
    lua_insert(L, -2);
    return 2;
}
} // namespace

std::string runScript(const std::string& prelude, const std::string& source, double timeLimit)
{
    g_stop = false;
    Context c;
    c.deadline = std::chrono::steady_clock::now() + std::chrono::milliseconds(long(timeLimit * 1000));

    lua_State* L = lua_newstate(alloc, &c);
    if (!L)
        return "error: not enough memory\n";
    lua_callbacks(L)->userdata = &c;
    lua_callbacks(L)->interrupt = interrupt;
    luaL_openlibs(L);

    static const luaL_Reg globals[] = {{"print", print}, {"warn", warn}, {"loadstring", loadstring}, {nullptr, nullptr}};
    lua_pushvalue(L, LUA_GLOBALSINDEX);
    luaL_register(L, nullptr, globals);
    lua_pop(L, 1);

    // The prelude defines the Roblox globals and returns run(scriptFunction).
    if (!load(L, prelude.data(), prelude.size(), "=RobloxMock") || lua_pcall(L, 0, 1, 0) != 0)
    {
        std::string error = std::string("error in mock: ") + lua_tostring(L, -1) + "\n";
        lua_close(L);
        return error;
    }
    if (!load(L, source.data(), source.size(), "=Script") || lua_pcall(L, 1, 0, 0) != 0)
    {
        const char* message = lua_tostring(L, -1);
        append(c, std::string("error: ") + (message ? message : "unknown error") + "\n");
    }
    lua_close(L);
    return c.out;
}

namespace
{
struct Files : Luau::FileResolver
{
    std::string source;
    std::optional<Luau::SourceCode> readSource(const Luau::ModuleName& name) override
    {
        if (name != "Script")
            return std::nullopt;
        return Luau::SourceCode{source, Luau::SourceCode::Script};
    }
};

struct Configs : Luau::ConfigResolver
{
    Luau::Config config;
    const Luau::Config& getConfig(const Luau::ModuleName&, const Luau::TypeCheckLimits&) const override
    {
        return config;
    }
};

// Roblox names the checker should accept; they are untyped.
const char* kDefinitions = R"(
declare game: any
declare workspace: any
declare script: any
declare Instance: any
declare Vector3: any
declare Vector2: any
declare CFrame: any
declare Color3: any
declare BrickColor: any
declare UDim: any
declare UDim2: any
declare Enum: any
declare task: any
declare function warn<T...>(...: T...): ()
declare function wait(seconds: number?): number
declare function spawn(callback: any): ()
declare function delay(seconds: number, callback: any): ()
declare function tick(): number
declare function time(): number
)";
} // namespace

std::string checkScript(const std::string& source)
{
    Files files;
    files.source = source;
    Configs configs;
    Luau::FrontendOptions options;
    options.moduleTimeLimitSec = 8.0;
    Luau::Frontend frontend(Luau::SolverMode::New, &files, &configs, options);
    Luau::registerBuiltinGlobals(frontend, frontend.globals);
    auto loaded = frontend.loadDefinitionFile(frontend.globals, frontend.globals.globalScope, kDefinitions, "@roblox", false);
    if (!loaded.success)
        return "error: could not load the Roblox names\n";
    Luau::freeze(frontend.globals.globalTypes);

    Luau::CheckResult result = frontend.check("Script");
    std::string out;
    for (const Luau::TypeError& error : result.errors)
        out += "line " + std::to_string(error.location.begin.line + 1) + ": " + Luau::toString(error) + "\n";
    for (const Luau::ModuleName& name : result.timeoutHits)
        out += name + ": type check took too long\n";
    return out.empty() ? "No type errors.\n" : out;
}
