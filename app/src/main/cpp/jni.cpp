#include "runner.h"
#include <jni.h>
#include <exception>

// Strings cross as UTF-8 bytes, because JNI's own UTF format breaks emoji.
static std::string text(JNIEnv* env, jbyteArray a)
{
    std::string s(env->GetArrayLength(a), '\0');
    env->GetByteArrayRegion(a, 0, s.size(), reinterpret_cast<jbyte*>(&s[0]));
    return s;
}

static jbyteArray bytes(JNIEnv* env, const std::string& s)
{
    jbyteArray a = env->NewByteArray(s.size());
    env->SetByteArrayRegion(a, 0, s.size(), reinterpret_cast<const jbyte*>(s.data()));
    return a;
}

extern "C" JNIEXPORT jbyteArray JNICALL Java_org_devartaqua_luausandbox_Luau_run(JNIEnv* env, jclass, jbyteArray prelude, jbyteArray source)
{
    try
    {
        return bytes(env, runScript(text(env, prelude), text(env, source), 10.0));
    }
    catch (const std::exception& e)
    {
        return bytes(env, std::string("error: ") + e.what() + "\n");
    }
}

extern "C" JNIEXPORT jbyteArray JNICALL Java_org_devartaqua_luausandbox_Luau_check(JNIEnv* env, jclass, jbyteArray source)
{
    try
    {
        return bytes(env, checkScript(text(env, source)));
    }
    catch (const std::exception& e)
    {
        return bytes(env, std::string("error: ") + e.what() + "\n");
    }
}

extern "C" JNIEXPORT void JNICALL Java_org_devartaqua_luausandbox_Luau_stop(JNIEnv*, jclass)
{
    g_stop = true;
}
