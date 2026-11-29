# FERAL Renaissance 16.5.0-rc1

## Changes

- Removed Local Stamina Conservation and its obsolete debug flag/configuration leases.
- Removed the related Endurance Movement experiment and its per-frame speed/direction overrides.
- Removed the expired Turtle/Crusher cross-species trial and delayed trial requests; ordinary diagnostic observations remain.
- Allocated ESP outlines and name tags only when requested, with independent toggle cleanup and no overlay records while both are OFF.
- Avoided redundant current-tab rebuilds, settings writes and initially disabled hearing listeners.
- Contained report-generation and serialization errors, reported failed save/copy accurately, and skipped diagnostic snapshot work while recording is paused.
- Made Territory movement restoration and event disconnection independent of earlier cleanup failures.
- Rejected activation if the staged GUI disappears.
- Required complete loader tests, module coverage and deterministic packaging in the release gate.

The retained hub has 27 registry entries and 30 source modules. Territory remains OFF by default. Native stamina observations are retained for normal decisions and diagnostics. The removal does not assert that every remaining client feature has been verified against the live server.

## Loading

Use the [16.5.0-rc1 launcher](../../feral-renaissance-v16.5.0-rc1-loader.lua) provided with this release. The launcher pins source commit `68e4fd0fc37bda2c6698df05b0c6bccb6282250d`. Its source commit and validation receipts are recorded in `CLEANUP_VERIFICATION.json`. Earlier launchers remain immutable and continue to load their original versions.

For a future session, run this exact immutable launcher:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/eaf299737dacab7cd3caad730c359c1b6f79c432/roblox-tools/feral-renaissance-v16.5.0-rc1-loader.lua"))()
```

Press **Right Shift** to open or close the menu.

## Rollback

The previous 16.4.3 release remains available from its original immutable launcher:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/668c018aa6cf95d4b401527999d99e995fe5ee1a/roblox-tools/feral-renaissance-v16.4.3-rc1-loader.lua"))()
```

For an installed desktop helper, the existing `%LOCALAPPDATA%\FERALInputBridge\rollback.ps1` restores its saved previous executable after verifying the backup hash and task path. Hub and helper installation are separate operations.

## Evidence and limits

The current local gate passes **239/239 behavioral scenarios**, compiles **33 files**, and checks all **30 source modules**. The current report records fresh official-Luau compilation and behavioral scenarios, including disabled-visual allocation, settings migration, diagnostic failures, injected cleanup failures and loader failure handling. Earlier test counts describe earlier releases; the new suite removes retired behavior tests and adds regression coverage for the cleanup.

A passing mocked suite establishes tested code behavior. [Hosted launcher validation](https://github.com/GSVexed/vexed-schematics/actions/runs/46238022763) and [hosted installer validation](https://github.com/GSVexed/vexed-schematics/actions/runs/46238295169) passed. Their public run identities are recorded in `CLEANUP_VERIFICATION.json`.

These build checks do not establish live server acceptance, sustained gameplay, damage/recovery effectiveness or an FPS improvement. PC installation and diagnostic records are maintained separately from this public source-validation record.
