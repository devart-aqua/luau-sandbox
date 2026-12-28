package org.devartaqua.luausandbox;

/** The native Luau engine. Text crosses as UTF-8 bytes. */
final class Luau {
    static {
        System.loadLibrary("luausandbox");
    }

    static native byte[] run(byte[] mock, byte[] source);

    static native byte[] check(byte[] source);

    static native void stop();
}
