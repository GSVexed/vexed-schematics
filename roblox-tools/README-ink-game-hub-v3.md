# Vexed Ink hub v3.1.2

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/main/roblox-tools/ink-game-hub.lua"))()
```

Run once in the lobby. **Right Shift** toggles the menu. **End** unloads. Close the menu during automatic cookie tracing so pointer input belongs to the cookie. No practice session is required; normal matches can supply live diagnostics.

Compilation and the offline regression suite pass. The new round adapters still need their first normal-match validation. Mock tests establish implemented behavior, not successful server acceptance in every mode or update.

## V3.1.2 file-save retry fix

A failed preference write previously left the dirty flag set and retried on every eligible lobby Heartbeat. The retained v3.1.1 regression reproduces 150 failed writes in four seconds after one menu drag. This establishes an uncontrolled retry defect; it does not establish the cause of every live application hang.

Preferences now apply immediately in memory. **Settings → Save preferences (lobby)** is the only preference writer. A manual attempt has an overlap guard and a 30-second cooldown, and failure leaves changes active without scheduling retries. A header click without movement no longer marks settings dirty. To retain changes after closing Roblox, save them explicitly in the lobby.

There are no automatic executor file writes from frame callbacks, lobby return, teleport or unload. Diagnostics remain bounded in memory and save only through **Session → Save diagnostics (lobby)**, also limited to one manual attempt per 30 seconds. Unsaved history can be lost when a client closes or teleports. Existing saved settings and recent valid diagnostic files can still be read at startup. Explicit saves still depend on the executor's filesystem implementation.

The regression covers the failed-writer case, edits, round changes, teleport, lobby return, emergency unload, a later successful manual retry and reentrant save attempts. The bootstrap uses protocol 1.2 and a minimum/fallback release of v3.1.2.

## V3.1.1 delayed-input fix

The old anti-idle handler used `VirtualUser:CaptureController()` and a separate right-button down/delayed-up pair. That pair bypassed the hub's input ownership, unload cleanup and release retry handling. A transient key-up exception was swallowed, leaving an untracked button held. A regression fixture reproduces that defect in the retained v3.1.0 bundle.

The replacement sends a short, owned right-button pulse through the normal input manager. Focus/typing/menu/camera gates remain. A physical right-button hold is respected. Release is independent of the captured camera and remains tracked across backend failures, focus loss and unload. Native fallback requires both press and release functions; an absent right-button function cannot accidentally select the left-button function. Anti-idle remains available. These tests establish input lifecycle behavior, not that this defect caused every reported game hang or that every executor's synthetic input resets the idle timer.

Startup emits one `[VEXED INK BOOT]` version marker. With diagnostics enabled, anti-idle emits small `[VEXED INK TRACE]` begin/outcome markers for post-hang correlation. They contain no names, chat, credentials or native game code. In-memory decision events remain bounded.

The owned autoexec bootstrap keeps its v1 ownership header. It cache-busts the stable-alias request and checks the declared release before executing it. A stale alias falls back directly to the known minimum release, without first running the old alias. It still makes zero requests in other universes, suppresses duplicate invocations within a job and resumes on a new job. Installation replaces only the recognized owned Ink autoexec file and preserves backups.

## V3.1 stability changes (4 December 2026)

- The render callback only counts frames. Context reads, helper input and optional work run on Heartbeat, with a 60 Hz upper limit for input helpers. Overlapping calls to a yielding adapter or input backend are excluded.
- A single frame of 100ms or more immediately pauses optional outlines/labels for four seconds, then uses a smaller visual budget before returning to normal. Interleaved slow frames also trigger reduced mode. Matching-key prompts, cookie input and recognized skill checks continue during recovery.
- Frame accounting includes wall-clock gaps that the engine delta can omit. Focus state is recorded with each interval to distinguish background throttling from an active session. Timing a helper does not measure its entire rendering cost.
- Player outlines are suppressed in the lobby. Normal rounds default to 12 nearest players, with at most six nearby name tags. The menu adjusts the player budget from 4 to 24. Reduced mode uses up to four players. Glass visuals are bounded to 18 nearby tiles, prioritizing the next classified tile; HNS doors are bounded to eight. Mingle uses small labels instead of highlighting entire room models. Classifications and compact guidance remain available when optional overlays pause.
- QTE holders are maintained through child events instead of enumerating the whole ImpactFrames root on every poll. Timing adapters use a small visible-control cache. Rope balance uses the existing bounded UI index. Index compaction shares the normal work/time budget.
- Native focus probing happens once at startup; window focus/input events maintain it afterward. The native focus function is no longer polled from the frame loop.
- Decisions stay in a bounded 600-event memory log. As of v3.1.2, checkpoints save only through **Save diagnostics (lobby)**. OFF stops collection. Client closure or teleport can lose an unsaved interval.
- A yielding file write cannot overlap another diagnostic flush, and events recorded during it remain dirty for the next save. End unload skips diagnostic encoding/file output so it can release input and remove the hub promptly.
- Finished owned collectors release their retained global reference. Bootstrap references move to the current hub; unrelated scripts are untouched. No forced garbage collection or whole-heap inspection runs.
- The bundle compiles once and no longer writes/loads a second cached core file. Teleport continuation requests the stable Ink-only release in the new client, avoiding a permanently stale local queued copy. Startup/unload do not write a cached core or continuation marker. A queued copy checks the current job in memory before doing any work. Network access is needed for the next-client update.

These changes reduce this hub's work. They do not establish that every stall comes from the hub or eliminate stalls in Roblox, the game, a graphics driver or an executor. Normal-match observations remain necessary to verify the resulting frame times.

**Glass legend:** green = the opposite tile has the replicated break flag in a complete, unmodified pair; red = this tile has the break flag; amber = unknown or modified. This is client evidence, not a guarantee of permanent unbreakability or protection from another player, a game update or server-only rules. The hub never shatters, changes or touches a tile for you.

## Implemented features

| Feature | Behavior and scope |
| --- | --- |
| Auto cookie | Finds the active native outline and traces remaining pieces with ordinary mouse input. No shape-name whitelist: it follows actual geometry. Releases before changing targets, waits for native progress and pauses after repeated stalls. No native completion flags or completion requests are fabricated. |
| Breathing backup | Reads fear, recognizes observed reductions/manual Q input, respects the breathing interval and yields to duels. Zero fear needs no breathing. |
| Fight / matching keys | Passive HBGQTE GUI observation, including with automation OFF. A measured ring fit supports different starting widths. Sends ordinary matching keys within the captured acceptance interval. Separates inputs, local grades and unknown outcomes. Never requires or replaces the native module. |
| Tug of War | Times native CircleBase/Arrow checks with an active Small/Medium/Large target and recognized displayed key. Also handles recognized horizontal target/mover layouts with an explicit key label. Unknown layouts wait and record their structure. Skill-check assistance does not guarantee a team win. |
| Recovery | Separate lunchbox checks use the native server-time estimate and goal. Explicit result feedback is recorded when available. |
| Rope balance | Corrects the native fall direction and stops on observed result/cancellation before the old UI finishes fading. |
| Pentathlon | Gonggi highlighted-piece selection and number sequences; Flying Stone centre timing; Spinning Top position/velocity control; Jegi start and descending-ball kick inputs. **Ddakji remains manual.** |
| Mingle | Current-room occupancy, suggested room and backup when requirements/streamed volumes are known. Considers capacity, distance, time and known closed doors. Carried players use their holder's position. Recommendations remain estimates. |
| Hide and Seek | Role colours, simple names specifically for this round, opposing-role filter, key-matched doors and exit flags. A door marker does not establish a clear walking route. |
| Player / guard outlines | Transparent interiors, health colours, optional usernames, range control and optional living guard-player outlines. Cleans up dead/removed targets. |
| Glass | Explicit replicated evidence, amber unknown/modifier outlines and numbered next-row guidance when grounded evidence is available. |
| Combat awareness | Nearby-player guidance in relevant rounds and cooldowns from native item attributes. No automatic dodge/block or damage prediction is claimed. |
| Camera | Zoom and optional FOV yield to scripted cameras, including cookie scenes. Restores values still owned by the hub on unload. |
| Display | Draggable/scalable menu, manually saved position/preferences, per-feature statuses, compact round display and explicit OFF controls. |
| Anti-idle | Owned right-button pulse with release retries; pauses during typing, interactions, menu use, loss of focus and scripted cameras. |

Predictive rope jumping and the reactive red-light brake are **OFF by default**. Rope prediction extrapolates a recognized native part and only acts while grounded in the native rope zone; collision prediction is experimental. The brake holds movement input after red, which does not establish that momentum, knockback or server movement checks have stopped.

The primary control path targets Windows mouse and keyboard. Unsupported backends/layouts wait rather than count an attempted action as a success.

## Input and cleanup

Helpers share key reservations and ownership. Focus loss, typing, unload and expired leases release owned input. A failed key-up remains tracked for another release attempt. Native OS input fallback requires observed/verified game focus. The hub does not change camera CFrame/CameraType, remove hazards or replace native handlers.

The universe guard is `7008097940`; other games return before initialization/file writes. Supported teleport APIs queue an Ink-only stable-loader request for the next client. The current-game helper loop makes no HTTP requests and does not modify an autoexec directory itself. The separately installed `ink-game-autoexec-v1.lua` bootstrap is Ink-only and fetches this stable release on a new client. An unloaded hub suppresses queued execution in the same job; autoexec can start it in a new job. Re-execution opens the existing menu; v3 unloads a running older version first and preserves its menu-open preference.

## Normal-match diagnostics

Diagnostics default ON in memory. A manual lobby save writes `VEXED_INK_DIAGNOSTICS_v2.json` plus a previous valid `.backup.json` checkpoint. They are bounded to 600 decision/result events and eight small active-minigame snapshots, including round/life changes, timing, attempted input, observed outcomes and errors. Chat and text boxes are excluded. No executor connection token, in-game decompilation or automatic network upload is involved.

Recent valid, manually saved history can be recovered in a new client. Unsaved history stays within the current client. OFF stops new recording/writes. Input counts remain distinct from wins. The separate bytecode collector remains available for a deliberate later investigation. A running copy is stopped at v3 startup to avoid concurrent broad recording during play.

## Validation

```bash
python roblox-tools/ink-game-hub-v3/build.py
luau-compile roblox-tools/ink-game-hub-v3.1.2.lua >/dev/null
python roblox-tools/ink-game-hub-v3/tests/run_tests.py --luau /path/to/luau
```

The suite also checks zero render-tree reads, no periodic file writes/native focus polls, single-stall recovery with QTE input still working, staged visual budgets, bounded compaction, callback-gap accounting, bootstrap/finished-collector reference cleanup, fast unload, and concurrent-checkpoint exclusion.

The suite also verifies a 10,000-node index across bounded batches, no settled rewalk, fresh/removal events, no world startup walk, adaptive recovery, stale same-key prompts, pointer takeover and bridge modifiers/streaming/round transitions. In the 6,000-node synthetic lobby, the old scanner visits 18,000 entries over two seconds; the v3 scanner visits zero. This is a deterministic work comparison, not a live FPS benchmark.

The suite covers 360 QTE timing cases and 40 frame-stall cases; 329 native-emulated cookie points including an unfamiliar shape; Tug circle timing; recovery results; balance cancellation; 27 native-model Spinning Top scenarios; Gonggi sequences; Jegi start/cooldown/descending windows; release failures; physical holds; focus/typing; pointer leases; Mingle/HNS rules and outline/name cleanup; complete mocked startup, camera absence, duplicate load, continuation/unload; bounded cross-teleport diagnostics and OFF behavior.

These tests do not reproduce Roblox rendering, executor permissions, network latency, every live UI variant or server validation. Normal-match diagnostics are the next evidence source. Automatic Ddakji, validated defensive combat inputs, complete ending automation and full live verification remain open research. A changed cookie projection or unrecognized Tug layout can require another adapter; neither is silently assumed supported.
