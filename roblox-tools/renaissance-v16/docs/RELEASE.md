# FERAL Renaissance 16.5.1-rc1

Hippo charge sprint/Burst now uses the native HUD colours, image plate opacity, icon/ghost tint and key pop. Recovery displays the native combat countdown, reads current Rest factors and distinguishes manual/automatic Rest and separate combat HP observations.

The [investigation](HIPPO_RECOVERY_REFINEMENT.md) explains the client evidence and limits. No server-accepted combat healing or menu bypass was established. This update preserves the 16.5.0 cleanup, 27 feature entries and Territory default OFF, and adds one presentation module (31 total).

## Loading

Run the [16.5.1-rc1 launcher](../../feral-renaissance-v16.5.1-rc1-loader.lua). Its immutable source commit, bundle digest and verification are recorded in `REFINEMENT_VERIFICATION.json`. Press **Right Shift** for the existing menu. Earlier launchers retain their original behavior.

## Rollback

The immediately previous cleanup release remains immutable:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/eaf299737dacab7cd3caad730c359c1b6f79c432/roblox-tools/feral-renaissance-v16.5.0-rc1-loader.lua"))()
```

This release does not change or reinstall the desktop hold helper. Its existing protocol is compatible. Hub hot reload and helper installation are separate operations.

## Validation

252/252 client scenarios pass with the pinned official Luau compiler/interpreter. The test runner compiles 34 files, checks parity for all 31 modules and requires the complete loader tests. The new cases cover both HUD skins and lifecycle/tween failures, native combat expiry, manual recovery measurements and accurate evidence attribution. 16.5.0 bundle and loader hashes join the earlier rollback guards.

Client tests establish code behavior; live appearance, server acceptance and effective recovery rates remain distinct observations. Hosted test receipts and local session receipts, if available, are recorded separately. Optional artifact upload is best effort so exhausted download storage does not mask the actual validation job result.
