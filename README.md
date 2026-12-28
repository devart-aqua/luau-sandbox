# Luau Sandbox

Write and run Luau on Android 5.0 and up, fully offline.

- **Run**: the official [Luau](https://github.com/luau-lang/luau) 0.751 VM and compiler
- **Check**: Luau's type checker (put `--!strict` at the top for strict mode)
- **Stop**: ends a running script

## Roblox API (a mock, not the real engine)

Nothing is drawn, there is no physics or networking, and only part of the API exists.

- `Instance.new`, parents and children, `FindFirstChild`, `WaitForChild`, `Clone`, `Destroy`, attributes
- `game:GetService`, `workspace`, `script`, `require` of a `ModuleScript`
- `task`, `wait`, `spawn`, `delay` (time is simulated, so waits finish instantly)
- `Vector3`, `Vector2`, `CFrame` (position only), `Color3`, `BrickColor`, `UDim2`, `Enum`
- `BindableEvent`, `RemoteEvent` (same script only)

`Check` treats the Roblox names as `any`.

## Get the APK

Open **Actions**, pick the latest **Build APK** run and download **luau-sandbox-apk**.

The build downloads Luau (MIT licence). The installed app needs no internet.
