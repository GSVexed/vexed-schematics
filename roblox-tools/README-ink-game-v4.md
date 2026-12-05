# Vexed Ink Game v4.0.0 — freeze-isolated modular rewrite

**Build status:** official Luau compiler and three dedicated v4 regression suites passed on 5 December 2026. **This is a development candidate, not a verified live freeze fix.**

## Why v4 is different

The user's game was stable with the Ink hub entirely absent, but froze again when v3.2.1 was installed in purportedly passive mode. Further source review confirmed that v3.2.1 *still* compiled the entire ~130 KB hub at startup, instantiated the full UI and multiple gameplay objects, connected heartbeat/render callbacks, and used recurring synchronous JSON/console diagnostics. The independent external recorder produced no recoverable checkpoints around the reported freeze. This establishes a strong case for isolating the hub infrastructure, **not a confirmed individual root cause**.

V4 is a split architecture, not another patch to v3.2's startup routine.

| Property | v3.2.1 passive | v4 SAFE startup |
| --- | --- | --- |
| Main Lua compilation | ~130 KB monolith | ~12 KB tiny core |
| Frame or render callbacks | Present | **Zero** |
| Input injection | Disabled in passive mode | **Not loaded or initialized** |
| QTE, cookie, world indexes | Initialized at startup | **Not loaded or initialized** |
| World outlines / HUD | Full interface created at startup | Menu created only on first Right Shift |
| Recurring JSON / console logging | Present | **None** |
| Teleport reloader | Present | **None** |
| Gameplay helper plugin | In memory | Separate **~89 KB** plugin downloaded and compiled only after explicit button press |

## Safe test progression

**Keep the owned Ink Game Potassium autoexec removed** during this test. The verified runner reported `INK_HUB_AUTOEXEC=ALREADY_ABSENT` on 5 December 2026; this file has not been silently reinstalled. Other games' loaders remain unchanged.

1. **Baseline:** restart Roblox and confirm Ink works with no hub.
2. **SAFE core only:** execute the line below once. Do *not* press Right Shift or Activate immediately; play long enough to compare with the earlier freezes. This startup installs one Right Shift/End input listener, no frame subscriptions or game scanner.
3. **UI-only test:** press Right Shift, inspect the new menu but leave the **ACTIVATE HELPERS** button untouched. If a freeze appears only now, the UI alone is a suspect.
4. **Active feature test:** click **ACTIVATE HELPERS** once and check match behaviour. The plugin is opt-in and may hitch once when first compiled. Press **UNLOAD GAMEPLAY HELPERS** to remove it while keeping the core.
5. **Clean return:** press End to unload the core, fully close Roblox, and don't execute a loader. A Roblox restart is still the strongest clean baseline.

### Immutable one-line manual loader

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/3614cd4e9d4c8be9b1adc54435895979b7ce2058/roblox-tools/ink-game-hub-v4.0.0.lua"))()
```

The core fetches the lazy feature package only after the user presses Activate. The feature fetch is pinned to build commit `fdc0416f1c56c96cf9a415eb2e83eace13834090`.

## Features preserved after opting in

- Timed fight/QTE input and outcome tracking, Cookie shape tracing and breathing backup
- Tug of War and recovery checks, Pentathlon assistance (Gonggi, Flying Stone, Spinning Top and Jegi), Rope balance and experimental jumping, Red Light brake
- Optional outline-only player ESP, role colours and HNS name tags
- Glass Bridge evidence classification, Mingle room guide and Hide & Seek key/exit information
- Optional zoom, FOV, threat awareness and anti-idle

**Default:** All gameplay code remains absent until explicitly activated. Even after activation, red-light braking, experimental jumping, ESP/overlays, zoom, FOV and anti-idle default to OFF. QTE/cookie/checks are on inside the activated plugin but are gated by native rounds.

**Not claimed:** Ddakji automation, unconditional wins, guaranteed server outcomes, anti-cheat evasion, guaranteed freeze removal, or fully persistent saved settings. Existing v3 game-specific adapters were copied into the opt-in engine and hardened where possible; their outcomes must be checked in live matches.

## Internal optimisation

The optional engine uses one Heartbeat scheduler (and **no RenderStepped hook**), throttles idle lobby polling, limits indexing to small batches, moves world and visual updates to a slower cadence, changes QTE setup from an eager large UI scan to event-driven tracking, and quarantines optional modules that repeatedly exceed budgets. It adds respawn/despawn guards and makes input cleanup resilient to disappearing streamed objects. No per-frame JSON, executor filesystem I/O, or automatic teleport injection exists in either package.

## Validation

- Build: Python reproducible split-bundle compiler
- Static: official Luau compiler for both entrypoints
- Core regression: zero frame/render/world work in SAFE mode, lazy UI and hotkey, unload and no foreign-game execution
- Engine regression: feature-only factory remains inert until started, one scheduler, lobby idle, match transition, Red Light brake, unload, no logging
- Stress regression: 6,000 unrelated QTE GUI nodes do not trigger eager `GetChildren()` scans

**Latest successful CI:** https://github.com/GSVexed/vexed-schematics/actions/runs/47529278030

## Important limitations

The videos and successful no-hub comparison strongly implicate the hub, but the independent Windows recorder collected no recent matching flight packets. The original freeze might involve executor/Luau interaction, UI allocation, old event loops, or something else; these are hypotheses. The new architecture eliminates much of the shared startup surface, but only a real controlled Roblox session can determine whether the freeze persists. Leave autoexec disabled until v4 SAFE, UI-only, and active modes each survive the user's normal play.
