# Vexed Ink — modular rebuild engineering notes

> Not yet tested in a live Ink Game match. The user reports normal gameplay with the previous hub absent, but still freezes with the earlier purportedly passive hub. Do not auto-install this build until the SAFE, UI-only, and optional gameplay modes have been separately checked. The old Potassium Ink autoexec is disabled; unrelated game loaders are preserved.

## Source of truth and why this is a rebuild

- Current universe guard: `7008097940`. The game's recently published server content may change; behavior is inferred from client names and UI rather than assumed server control.
- The previous v3.2.1 "passive" candidate compiled a **~130 KB monolith** and still allocated modules, connected listeners and emitted diagnostics, so it was never a valid truly minimal control.
- The independent Windows flight recorder did not capture a frozen-stack trace in the relevant observations. The hub is a strong suspect due to successful no-hub control, but no individual module is proven responsible.
- Roblox creator guidance warns that Lua work runs synchronously and long frame callbacks, deep tree traversal and serialisation can block frames. This code avoids these patterns by default.

## Runtime architecture

**SAFE core** (`src/core.luau`): single hotkey listener, validates game ID and session job, refuses to overlap an earlier running Ink hub, lazy menu, user-approved settings in memory, on-demand diagnostics. **No RunService listeners, world indexes, input simulation, network polling, automatic teleport queueing, JSON recording or file I/O while idle.** One guarded downloader is only triggered by pressing ACTIVATE. It supports generation-token cancellation when closing or unloading.

**Feature package** (`src/engine.luau` + adapters): separate compiled package, never loaded by SAFE startup. Starts one Heartbeat scheduler with budgets and cleanup, and only activates modules when the user opts in. High-frequency native QTE gets priority; lower-priority scans, world updates and camera work are shed when their combined tick exceeds a roughly **3.6 ms** soft budget. The engine pauses gameplay input during menu/text entry, suspends visuals after >150 ms frame stalls, quarantines repeated slow optional calls, and unloads all gameplay modules after repeated severe >450 ms stalls or repeated >60 ms adapter spikes.

**Events and world indexes**: bounded indexes and event-driven prompt discovery avoid whole-map startup scans. They do not perform per-frame unbounded tree traversal. Mingle uses the **24 nearest feasible rooms** and one cached contestant-position snapshot, instead of multiplying every room by every player. Turning off the visual master switch cancels room/glass world indexing; the guide setting can re-enable it explicitly.

**Input**: reservations, focus checks, manual pointer takeover, held-key timeouts, exact press/release backend pairing and guarded retries. A menu open or emergency stop releases assisted inputs immediately. No server reward changes or game remotes are forged.

**Camera and GUI**: FOV/zoom are opt-in, set at low cadence only on native third-person camera, and restore previous values when disabled. GUI is created on first Right Shift, uses a responsive draggable layout, clean event disconnection, four tabs and a dedicated diagnostics/performance control. Diagnostic JSON only encodes if the user explicitly clicks Copy. A busy download can be cancelled before execution.

## Feature compatibility & evidential confidence

| Round/system | Assistance | Confidence |
| --- | --- | --- |
| Fighting/QTE | Latest matching key ring timing, retries and local outcome classification | 360 mock timing cases plus 40 stalls; **live results not yet verified in this build** |
| Dalgona | Native remaining outline mouse tracing + breathing; stall guard | 329 emulated points across old shapes; live pending |
| Tug of War | Circle or linear bar checks and input ownership | Legacy fixture passed; live pending |
| Pentathlon | Gonggi keys/pieces, Flying Stone centre, Spinning Top velocity balancing, Jegi kick windows | 27 Top scenarios passed; live pending |
| Ddakji | **Guide only**, native power-meter reading and aiming hint, no fabricated completion | New fixture passed; aiming/throw automation not validated |
| Jump Rope | Balance prompts; optional predictive jump **defaults OFF** | Regression mock passed; collision results unverified |
| Red Light | Native TrafficLight signal, optional brake **defaults OFF** | Mock event and cleanup passed |
| Glass Bridge | Outline based only on explicit break/clear evidence; unknown and modified tile states clearly marked | Legacy classification regression passed; does not guarantee future server behavior |
| Mingle | Room count, travel feasibility, nearest 24 room candidates | 80-room/60-player stress passed; live unknown |
| Hide and Seek | Native keys/doors/exits, outline-only player ESP with role/health colours | Legacy role/door regression passed |
| Camera/anti-idle | Optional zoom, FOV, tracked idle mouse | Off by default; focus/restore unit tests passed |

The GUI never claims unverified effects are server-recognised. No automatic Ddakji, guaranteed wins, points, or anti-detection guarantees are asserted.

## Test matrix

1. Reproducibly build SAFE core and feature bundle from this folder.
2. Compile both files with official Luau binaries.
3. Run six+ dedicated v4 mock fixtures: safe zero-work boot, feature activation/unload, QTE 6,000 UI items, Ddakji guidance, Mingle 80 rooms × 60 players, plugin cancellation, corrupted preferences, emergency freeze auto-unload, session/singleton isolation, input pause and camera restoration.
4. Replay **eight historical v3 round-specific fixtures against the current v4 adapters**, including 360 QTE timing cases and 27 Spinning Top control scenarios.
5. Release bundles only from the current branch revision when all checks pass. The loader must point to immutable, tested commits.

### Release and test process

Do not enable Potassium Ink autoexec during freeze isolation. Start a fresh Roblox client with no Ink hub, manually load the immutable SAFE core, play through the lobby without opening the menu, then open Right Shift and test the GUI, then opt into the feature package. If the freeze returns at any stage, fully restart Roblox for the next comparison. The diagnostic mode has on-demand local error counters, which do not entail synchronous console logging.

Passing mocked tests does **not** establish real Ink Game/Potassium stability. That must be evaluated by the user's actual matches, and no new build should be called freeze-free before then.
