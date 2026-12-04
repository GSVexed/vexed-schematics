# Vexed Ink hub v2.0.0

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/main/roblox-tools/ink-game-hub.lua"))()
```

Run once in the lobby. **Right Shift** toggles the menu. **End** unloads. Close the menu during automatic cookie tracing so pointer input belongs to the cookie. No practice session is required; normal matches can supply live diagnostics.

Compilation and the offline regression suite pass. The new round adapters still need their first normal-match validation. Mock tests establish implemented behavior, not successful server acceptance in every mode or update.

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
| Glass | Classified pairs use replicated break flags and note known modifiers. Unknown pairs receive no safe classification. |
| Combat awareness | Nearby-player guidance in relevant rounds and cooldowns from native item attributes. No automatic dodge/block or damage prediction is claimed. |
| Camera | Zoom and optional FOV yield to scripted cameras, including cookie scenes. Restores values still owned by the hub on unload. |
| Display | Draggable/scalable menu, saved position, per-feature statuses, compact round display, local preferences and explicit OFF controls. |
| Anti-idle | Pauses during typing, interactions, menu use, loss of focus and scripted cameras. |

Predictive rope jumping and the reactive red-light brake are **OFF by default**. Rope prediction extrapolates a recognized native part and only acts while grounded in the native rope zone; collision prediction is experimental. The brake holds movement input after red, which does not establish that momentum, knockback or server movement checks have stopped.

The primary control path targets Windows mouse and keyboard. Unsupported backends/layouts wait rather than count an attempted action as a success.

## Input and cleanup

Helpers share key reservations and ownership. Focus loss, typing, unload and expired leases release owned input. A failed key-up remains tracked for another release attempt. Native OS input fallback requires observed/verified game focus. The hub does not change camera CFrame/CameraType, remove hazards or replace native handlers.

The universe guard is `7008097940`; other games return before initialization/file writes. Supported file/teleport APIs save a self-contained core and queue local-only continuation. The hub makes no HTTP requests after the initial loader and installs no permanent autoexec file. Unload writes a stop marker respected by queued copies. Re-execution opens the existing menu; v2 unloads a running older version first.

## Normal-match diagnostics

Diagnostics default ON and save `VEXED_INK_DIAGNOSTICS_v2.json` plus a previous valid `.backup.json` checkpoint. They are bounded to 1,400 decision/result events and eight small active-minigame snapshots, including round/life changes, timing, attempted input, observed outcomes and errors. Chat and text boxes are excluded. No executor connection token, in-game decompilation or automatic network upload is involved.

Recent history carries across teleport segments, so returning to the lobby does not immediately erase the match. OFF stops new recording/writes. Input counts remain distinct from wins. The separate bytecode collector remains available for richer later investigations and is not silently started by this hub.

## Validation

```bash
python roblox-tools/ink-game-hub-v2/build.py
luau-compile roblox-tools/ink-game-hub-v2.0.0.lua >/dev/null
python roblox-tools/ink-game-hub-v2/tests/run_tests.py --luau /path/to/luau
```

The suite covers 360 QTE timing cases and 40 frame-stall cases; 329 native-emulated cookie points including an unfamiliar shape; Tug circle timing; recovery results; balance cancellation; 27 native-model Spinning Top scenarios; Gonggi sequences; Jegi start/cooldown/descending windows; release failures; physical holds; focus/typing; pointer leases; Mingle/HNS rules and outline/name cleanup; complete mocked startup, camera absence, duplicate load, continuation/unload; bounded cross-teleport diagnostics and OFF behavior.

These tests do not reproduce Roblox rendering, executor permissions, network latency, every live UI variant or server validation. Normal-match diagnostics are the next evidence source. Automatic Ddakji, validated defensive combat inputs, complete ending automation and full live verification remain open research. A changed cookie projection or unrecognized Tug layout can require another adapter; neither is silently assumed supported.
