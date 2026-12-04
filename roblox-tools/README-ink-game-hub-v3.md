# Vexed Ink hub v3.0.1

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/main/roblox-tools/ink-game-hub.lua"))()
```

Run once in the lobby. **Right Shift** toggles the menu. **End** unloads. Close the menu during automatic cookie tracing so pointer input belongs to the cookie. No practice session is required; normal matches can supply live diagnostics.

Compilation and the offline regression suite pass. The new round adapters still need their first normal-match validation. Mock tests establish implemented behavior, not successful server acceptance in every mode or update.

V3.0.1 also removes an unnecessary helper redefinition when resolving object parts.

## V3 changes (4 December 2026)

Performance work takes priority in this release. This changes the hub's work; it does not change Roblox graphics, drivers, Windows settings or another hub.

- Replaces repeated broad UI traversals with event-maintained indexes, initialized in bounded batches. Inactive Tug/Pentathlon indexes remain empty. Navigation indexes only the active Mingle/HideAndSeek map; there is no 70,000-object world startup scan.
- Shares a background walk budget: normally at most 64 small work units and a soft 0.7ms deadline per Heartbeat, reduced under frame pressure. One native engine call cannot be preempted. Cookie indexing has a separate 48-unit / soft 0.25ms budget only while tracing.
- Traces cached cookie points in native discovery order. Removes per-frame point-array rebuilding and repeated full nearest-point projection searches. A physical mouse hold/movement pauses and releases automatic tracing; synthetic mouse movement is recognized separately.
- Keeps timing-sensitive helpers responsive. Optional snapshots pause under pressure; visual updates slow to 0.75 seconds and nearby player outlines fall from a maximum of 64 to 32. Usernames are limited to nearby targets (250 studs, at most 24). Normal visual updates run every 0.4 seconds. Unchanged visual/UI properties are left alone; closed-menu rows are not rewritten.
- Stops our older `VEXED_INK_CAPTURE` collector through its own stop method if still running. It does not start another raw bytecode recording. Local decision diagnostics remain available.
- Writes routine diagnostics at most every 20 seconds, retaining a prior checkpoint periodically and on explicit saves/unload. Routine file writes yield to active duels, held cookie tracing and Tug. Teleport/unload saves remain explicit checkpoints.
- Adds 10-second frame summaries and measured adapter call durations, including FPS, a histogram upper bound for p95 frame duration, worst frame, average measured adapter time per frame and maximum individual adapter call. Session displays the latest completed interval. These are wall-clock observations, not complete CPU/GPU attribution or proof of causality.
- Newer same-key QTE prompts supersede stale prompts. Ambiguous equal-time duplicates wait. Input ownership, result distinctions and existing round adapters are retained.
- Glass now has explicit clear / break / unknown / modified states, observes shatter feedback and refreshes changed attributes. The next-tile guide requires a recognized numbered row under the grounded player and a complete, unmodified following pair. Unknown, broken, incomplete, ambiguous and modified evidence never receives a green next-tile recommendation.

**Glass legend:** green = opposite tile has the replicated break flag in a complete, unmodified pair; red = this tile has the break flag; amber = unknown or modified. This is client evidence, not a guarantee of permanent unbreakability or protection from another player, a game update or server-only rules. The hub never shatters, changes or touches a tile for you.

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
| Display | Draggable/scalable menu, saved position, per-feature statuses, compact round display, local preferences and explicit OFF controls. |
| Anti-idle | Pauses during typing, interactions, menu use, loss of focus and scripted cameras. |

Predictive rope jumping and the reactive red-light brake are **OFF by default**. Rope prediction extrapolates a recognized native part and only acts while grounded in the native rope zone; collision prediction is experimental. The brake holds movement input after red, which does not establish that momentum, knockback or server movement checks have stopped.

The primary control path targets Windows mouse and keyboard. Unsupported backends/layouts wait rather than count an attempted action as a success.

## Input and cleanup

Helpers share key reservations and ownership. Focus loss, typing, unload and expired leases release owned input. A failed key-up remains tracked for another release attempt. Native OS input fallback requires observed/verified game focus. The hub does not change camera CFrame/CameraType, remove hazards or replace native handlers.

The universe guard is `7008097940`; other games return before initialization/file writes. Supported file/teleport APIs save a self-contained core and queue local-only continuation. The hub makes no HTTP requests after the initial loader and does not modify an autoexec directory itself. The separately installed `ink-game-autoexec-v1.lua` bootstrap is Ink-only and fetches this stable release on a new client. Unload writes a stop marker respected by queued copies. Re-execution opens the existing menu; v3 unloads a running older version first and preserves its menu-open preference.

## Normal-match diagnostics

Diagnostics default ON and save `VEXED_INK_DIAGNOSTICS_v2.json` plus a previous valid `.backup.json` checkpoint. They are bounded to 1,400 decision/result events and eight small active-minigame snapshots, including round/life changes, timing, attempted input, observed outcomes and errors. Chat and text boxes are excluded. No executor connection token, in-game decompilation or automatic network upload is involved.

Recent history carries across teleport segments, so returning to the lobby does not immediately erase the match. OFF stops new recording/writes. Input counts remain distinct from wins. The separate bytecode collector remains available for a deliberate later investigation. A running copy is stopped at v3 startup to avoid concurrent broad recording during play.

## Validation

```bash
python roblox-tools/ink-game-hub-v3/build.py
luau-compile roblox-tools/ink-game-hub-v3.0.1.lua >/dev/null
python roblox-tools/ink-game-hub-v3/tests/run_tests.py --luau /path/to/luau
```

The suite also verifies a 10,000-node index across bounded batches, no settled rewalk, fresh/removal events, no world startup walk, adaptive recovery, stale same-key prompts, pointer takeover and bridge modifiers/streaming/round transitions. In the 6,000-node synthetic lobby, the old scanner visits 18,000 entries over two seconds; the v3 scanner visits zero. This is a deterministic work comparison, not a live FPS benchmark.

The suite covers 360 QTE timing cases and 40 frame-stall cases; 329 native-emulated cookie points including an unfamiliar shape; Tug circle timing; recovery results; balance cancellation; 27 native-model Spinning Top scenarios; Gonggi sequences; Jegi start/cooldown/descending windows; release failures; physical holds; focus/typing; pointer leases; Mingle/HNS rules and outline/name cleanup; complete mocked startup, camera absence, duplicate load, continuation/unload; bounded cross-teleport diagnostics and OFF behavior.

These tests do not reproduce Roblox rendering, executor permissions, network latency, every live UI variant or server validation. Normal-match diagnostics are the next evidence source. Automatic Ddakji, validated defensive combat inputs, complete ending automation and full live verification remain open research. A changed cookie projection or unrecognized Tug layout can require another adapter; neither is silently assumed supported.
