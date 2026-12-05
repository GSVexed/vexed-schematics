# Vexed Ink hub v3.2.0

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/main/roblox-tools/ink-game-hub.lua"))()
```

**Right Shift** toggles the menu. **End** unloads. Close the menu for automatic cookie tracing. Normal matches supply diagnostics; practice is not required.

## Automatic saving and independent freeze recording

The Windows companion **Vexed Ink Diagnostics** saves outside Roblox. It receives bounded hub checkpoints over the existing local Potassium connection, verifies preference writes by reading the saved bytes back, and acknowledges the saved revision. The hub shows saved status only after that receipt. **Manual saving is optional.** Normal checkpoints target a five-second interval; final checkpoints are emitted on teleport and unload.

The hub no longer calls executor `readfile` or `writefile`, including at startup. Previously saved preferences are migrated by the companion and restored into the new hub through its own guarded method. A delayed restore cannot overwrite changes the player has already made. No stored preferences are replaced with default settings while restoration is pending. If the companion or connection is unavailable, the interface reports that state and retains a bounded memory buffer; it does not silently fall back to the executor filesystem.

The separate recorder keeps running when Roblox freezes or closes. After an Ink-only marker identifies the session, it records bounded process CPU/memory data, window responsiveness, focus, hub frame measurements, slow adapters and sampled native-input begin/end markers. During a sustained hang it also records thread wait-reason counts. Reports retain the last checkpoint, pending observed markers, recent process samples and matching Windows Roblox application error/hang events. A thirty-second observation window remains after hub unload to support comparison with the helpers stopped.

All files live in the owned Windows folder `%LOCALAPPDATA%\ChatGPT-PCLab\InkFlight`. Two rotating flight logs are capped at approximately 4 MB each, with a bounded latest report, verified preferences and health receipts. The task starts at user sign-in and does not attach/inject, launch games, alter other autoexec files or change graphics, drivers or system policy. Authentication stays in the existing local DPAPI store. The recorder does not listen on a network port or upload recordings by itself. Requested retrieval uses the project's existing private transfer workflow.

Diagnostic packets exclude chat, text boxes, player identities, connection credentials and native game source. Diagnostics OFF stops new game/process diagnostic collection after the next control packet; preference autosaving remains available. Logs that were already saved remain available for review.

A process hang can prevent the final in-game marker from being produced. The recorder preserves evidence of where activity stopped, but a heartbeat gap, pending marker or faulting module alone does not establish an exact root cause. This release does not claim every reported freeze is solved before live verification.

## Lobby and rendering performance

Settled lobby context polling is limited to roughly twice per second and background work to once per second. Gameplay input helpers sleep in that state and wake when the round starts. Pending owned input releases remain responsive. The render callback only updates bounded frame counters and includes wall-clock gaps that an engine delta can omit.

A severe stall pauses optional outlines briefly, then restores them with a smaller budget. Timing helpers remain active in actual rounds. Player outlines are suppressed in the lobby. Normal rounds default to 12 nearest outlines and at most six name tags; reduced mode uses up to four players. Glass and door visuals have separate nearby-object caps. GUI indexes use bounded batches and do not repeatedly walk a settled tree. Native focus probing runs once at startup, with focus events maintaining state afterward.

## Features

| Feature | Scope |
| --- | --- |
| Auto cookie | Traces the active native outline, including unfamiliar shapes, with ordinary mouse input; progress gating, stall limits and cleanup. No fabricated completion result. |
| Breathing backup | Reads fear and respects observed breathing intervals, manual inputs and duels. |
| Matching keys | Observes native QTE rings and displayed keys; measured acceptance timing, local outcome tracking and stale-prompt suppression. |
| Tug / recovery | Recognized circle and bar checks; server-clock lunchbox recovery and result tracking. Unknown layouts wait. |
| Rope / Pentathlon | Balance correction, Gonggi, Flying Stone, Spinning Top and Jegi assistance. Ddakji remains manual. Predictive rope jumping defaults OFF. |
| Mingle | Room occupancy/capacity guidance and backups from available replicated evidence. |
| Hide and Seek | Role colours, simple per-round names, opposing-role filtering, key-compatible doors and exit flags. |
| Player / object outlines | Transparent interiors, optional minimal names, health/role colours, range/budget controls and dead-target cleanup. |
| Glass bridge | Green: a complete, unmodified pair has clear replicated evidence. Red: explicit break flag. Amber: unknown or modified. Next-row guidance does not guarantee permanent unbreakability or server-only safety. |
| Camera / anti-idle | Zoom and optional FOV yield to scripted cameras. Owned idle input respects focus, typing, menu use and physical holds; release failures remain tracked. |
| Controls | Scalable/draggable menu, automatic preferences, per-feature OFF controls and compact in-round guidance. Reactive red-light braking defaults OFF. |

Helpers share input ownership, reservations and pointer leases. Focus loss, typing and unload release owned input. The hub does not replace native handlers, fabricate game results, set camera CFrame/CameraType or remove hazards. Helpers remain subject to live UI changes, executor support, network latency and server validation.

## Validation

```bash
python roblox-tools/ink-game-hub-v3/build.py
luau-compile roblox-tools/ink-game-hub-v3.2.0.lua >/dev/null
python roblox-tools/ink-game-hub-v3/tests/run_tests.py --luau /path/to/luau
```

Regressions cover zero executor filesystem calls, host restore/acknowledgement, authoritative user edits, bounded checkpoint replay, transport backoff, diagnostic OFF, sampled slow-call evidence, idle-lobby cadence and gameplay wakeup. Existing QTE, cookie, Tug, recovery, balance, Pentathlon, input cleanup, visual budgets, bridge modifiers and lifecycle checks remain included. Windows self-tests exercise real atomic writes and byte readback, failure backoff, startup restoration, console-envelope parsing, event-field filtering and post-exit export.

These tests do not reproduce live Roblox rendering or establish that every game mechanic succeeds on the server. Actual freeze causality and all new round variants still require normal-session evidence.
