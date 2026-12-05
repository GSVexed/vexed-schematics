# Vexed Ink — complete modular rebuild and stability-isolation release

**Status (5 December 2026):** Built and compiled by official Luau tools. **6 dedicated new regression suites and 8 historical round-specific suites passed.** Experimental branch release, **not automatically installed in Potassium** and not yet tested in the user's running Roblox client.

**Immutable SAFE core commit:** `a78205a73d8f4808bc04df8f0e04634148859580`.

**Immutable gameplay feature commit:** `c9cebe6e804623eb76d408d99f101a4ad25c6b9d`.

The original Ink autoexec `VexedInkGameHub.lua` was verified **absent** by the user's Windows runner after the v3.2.1 passive freeze; no other Potassium game loaders were touched.

## Why the overhaul was necessary

- The user's Medal clip showed a sustained game freeze. Ink worked during a fresh no-hub test but froze again with v3.2.1 "passive".
- That older "passive" startup was not genuinely minimal: it still compiled a ~130 KB complete hub, allocated all game modules, attached live heartbeat/render hooks, constructed a full UI and ran periodic console diagnostics. These are **plausible contributors**, not a proven single root cause.
- The independent PC recorder had no matching frozen-code/heartbeat trace for that last test. We therefore redesigned components to be separately observable, with a truly minimal baseline instead of claiming to have found the exact stalled Lua instruction.
- Ink's server/client may change after game updates. Claims of guaranteed match outcomes or definitive anti-freeze have **not** been made.

## Fundamental new architecture

| Area | Rebuilt behaviour |
| --- | --- |
| SAFE startup | Only ~19 KB, Ink universe guard, single Right Shift/End input listener, no UI allocated until first menu open |
| Feature package | Separate ~96 KB client script fetched, compiled and started **only after pressing ACTIVATE** |
| Frame callbacks in SAFE | **None**: no RenderStepped/Heartbeat, no ongoing scans |
| Active scheduling | One Heartbeat listener with a measured 3.6 ms soft work budget; priority given to native timing prompts |
| Watchdog | Idle cadence, optional-module quarantine, stall recovery, automatic gameplay emergency unload after repeated severe stalls |
| Event & world scans | Bounded tree index; 6,000-node QTE lobby stress tests pass with no eager full child scan |
| Mingle | One cached player-position snapshot and at most 24 closest rooms; tested with 80 rooms and 60 players |
| World visuals | No fill on player outlines, health/role colors, limited tags and targets; geometry indexing stops when visuals OFF |
| Input | Ownership/leases, focus checks, manual pointer takeover, menu and typing safety, forced release on unload |
| Menus | Draggable, responsive four-tab UI; live settings, error counters, diagnostic copy on explicit click, performance presets |
| Settings | Validates and clamps corrupt settings; saved in *current client memory only* to avoid risky recurring executor file I/O |
| Camera | Optional zoom/FOV at low cadence; immediately restores owned changes when switched OFF |
| Loading | Cancellation token stops outdated network/plugin loads from activating after unload |
| Session scope | Won't overlap a running legacy hub; discards stale singleton on a different Roblox server job |

## Minigame and world feature matrix

- **Fighting/QTE**: latest overlapping prompt, native ring duration/pressed result handling; 360 timing and 40 stall mock cases passed. Client-visible outcome status is not assumed to equal a server win.
- **Dalgona**: shape-independent native cookie outline tracing and breathing backup; 329 points tested in historic mocks. Clicking is based on actual outline parts, never fabricated completion.
- **Tug of War**: native circle / bar prompts, input key and release safety; updated regression passed.
- **Pentathlon**: Gonggi numbered sequence/pieces, Flying Stone timing, Spinning Top directional balancing, Jegi near-foot kick timing; historical tests passed.
- **Ddakji**: new **native meter guide** with power percentages when exposed, aiming hint, lightweight ephemeral HUD and proper cleanup. Throw/aim is still manual because current evidence does not support verified server-recognised automatic completion.
- **Jump Rope**: balance assistance; predictive jumping remains experimental and OFF by default.
- **Red Light Green Light**: signal-driven input brake; OFF by default to avoid unexpected control lock.
- **Mingle**: room counts/feasibility and nearby room recommendations; bounded to keep crowded sessions smooth.
- **Hide and Seek**: native key/door/exit hints, roles and outline-only player ESP.
- **Glass Bridge**: explicit break vs clear evidence, unknown/modified states highlighted without assuming missing flags mean safe.
- **Extras**: optional anti-AFK, extended zoom, custom FOV, combat/threat awareness, compact names and GUI controls.

**Not claimed**: guaranteed minigame wins, Ddakji auto-throw, server-side data modifications, anti-detection, or proof that a new build cannot freeze.

## Immutable manual test loader

Keep autoexec disabled until the controlled stages have been observed in real matches.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/a78205a73d8f4808bc04df8f0e04634148859580/roblox-tools/ink-game-hub-v4.0.0.lua"))()
```

1. Fully restart Roblox and join Ink Game with Potassium attached. Use **only this loader**, not the older Ink hub.
2. **SAFE-only:** execute it, leave Right Shift menu closed, and play normally. SAFE has no recurring game callbacks.
3. **UI-only:** open Right Shift, inspect the controls, keep gameplay button OFF. Close and compare performance.
4. **Active mode:** press ACTIVATE only if SAFE and UI stages are stable; start with the Balanced preset and optional visual/experimental features OFF.
5. **Unload:** press UNLOAD GAMEPLAY HELPERS to return to SAFE, or **End** to shut down. Fully restart Roblox to return to a genuine no-hub baseline.

This is a real A/B comparison, rather than automatic deployment to a game that has previously frozen.

## CI/test evidence

- Official Luau compiler accepted both output scripts.
- Both bundles are generated from source and validated in isolated GitHub Actions.
- Six dedicated checks: SAFE startup, engine lifecycle/emergency stop, Ddakji guide, loading cancellation/UI, 80-room Mingle workload and 6,000-object QTE startup.
- Eight historical mechanics suites: Checks/Tug, Cookie, Glass, Input, Navigation, Pentathlon, QTE and Visuals. **360 native QTE timing cases and 27 Spinning Top control scenarios** among them.
- Everything is pinned to immutable commits and remains on `feat/ink-game-v4-20261205` until successful live confirmation.

**Final validation:** https://github.com/GSVexed/vexed-schematics/actions/runs/47530296982

**Detailed engineering and limitations:** https://github.com/GSVexed/vexed-schematics/blob/feat/ink-game-v4-20261205/roblox-tools/ink-game-hub-v4/README.md

Use this project as the new baseline. Further live testing may reveal features to fix, especially after any new Ink Game patch.
