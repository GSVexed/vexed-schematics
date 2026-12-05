# Birmingham collector — bootstrap v1.0.1, capture engine v1.0.0

For **[NEW] Birmingham Vehicle Simulator**, place **136884392693398**, universe **10780119387**. The official Roblox game API was checked before setting these guards. The older Birmingham universe is not included.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/main/roblox-tools/bvs-collector.lua"))()
```

Attach Potassium to this game, then execute once. The collector begins only when executed. It adds no gameplay hub or automatic execution file. Duplicate execution checks the owned local acknowledgement bridge and returns the current recording status, including when executor calls have separate global environments. The bridge is an invisible local ScreenGui with ResetOnSpawn disabled; it does not change the game HUD or server state.

The separate **Vexed Birmingham Collector** Windows saver is prepared on the project PC. Watch the executor console for **[VEXED BVS] Autosaved on PC**; that message requires a successful PC write and acknowledgement. No manual save is needed. The saver receives only the Birmingham collector protocol, uses the existing local connection, and keeps credentials on the PC. Its files are under `%LOCALAPPDATA%\ChatGPT-PCLab\BVSCollector\captures`.

## Broad capture

| Area | Recorded evidence |
| --- | --- |
| Scripts and modules | Inventory and raw readable bytecode from game-owned client containers, linked to instance IDs. No module `require`, script `Source` read, in-game decompilation or heap/environment dump. |
| Replicated/world data | Resumable baseline and streamed additions/removals across ReplicatedStorage, ReplicatedFirst, client starter templates, local PlayerScripts/PlayerGui/Backpack, Workspace, Teams, Lighting and SoundService. Parent/class/name IDs, attributes, tags and class-specific property snapshots. Mesh/texture/sound asset identifiers are recorded; external asset binaries are not downloaded. |
| Vehicles | Seats, assemblies, body/wheel geometry, physical properties, joints, springs, hinges and relevant force/controller properties. Own-car position, velocity, acceleration, angular velocity, throttle/steer and assembly mass; wheel/chassis contact rays and road normals. |
| Other cars and players | Pseudonymous player/team/wanted/bounty state, available occupant/seat references, and sampled streamed vehicles. A missing non-replicated occupant is recorded as unknown, not assumed empty. |
| Minimap and HUD | GUI structure, dimensions, layout, colours, displayed values, marker references, visibility and viewport-camera transforms. Map/driving/wanted controls receive a faster sampling pass. |
| Network evidence | Read-only network-owner query where supported, received game-remote observations and motion-discontinuity candidates. No remotes are fired or invoked, and no outbound handlers are hooked. |
| Diagnostics | Frame/callback cost, discovery progress, queue pressure, failed/oversize bytecode, truncations and PC-side process/liveness observations. |

Drive and play normally. Bytecode extraction waits until you are **out of a vehicle, focused and idle for eight seconds**, and until the PC has saved the pre-call marker. Continue leaving the collector running on foot after driving to let queued script exports finish. Native extraction is paced and stops while seated; encoding and discovery back off during poor frame times. A single native API call cannot be forcibly preempted, so its duration is measured and its begin marker is saved separately.

The collector does not change acceleration, braking, grip, steering, speed, collision, wanted status or the minimap. This recording is the evidence for designing those features later. Network ownership or a local visual change alone does not prove that a proposed modification will be accepted by the server.

## Saving and coverage

Instance discovery is split across frames with a 48-work-item / approximately 0.5 ms target. Rendering callbacks only measure frames. The transport replays unacknowledged rows, fragments large metadata, limits packets to 12 KB and keeps a roughly 2 MiB bounded in-game queue. Discovery pauses before it can fill that queue. The PC stores ordered JSONL parts, verifies manifests and assembles/checksums bytecode outside Roblox. Saved records survive closing the game. Unacknowledged tail data can still be lost if a client closes abruptly.

This is broad **client-visible capture**, not a promise to record every server fact or every intermediate frame. Private server scripts, areas that never stream in, destroyed scripts already gone before startup, unreadable bytecode and unsupported properties remain gaps. Class property sets are explicit; arbitrary engine state is not reflected. Chat, text entry, executor state and common credential metadata are excluded. Player names are replaced with session aliases. Unknown or unsupported types are tagged.

Coverage counters report incomplete discovery, failed bytecode, metadata truncation, dynamic sample drops and observer limits. Limits include 128 sampled players/vehicles, 512 received-remote observers, a 16 MiB individual bytecode bound, a 65,536-entry discovery queue and a 1 GiB raw-ledger budget per session. These do not silently mean a capture is complete. Sampling is approximately 10 Hz for the occupied vehicle, 2 Hz for contact/HUD work and 1 Hz for player/vehicle rosters. Large inventories and script queues need time to finish.

To stop collecting and drain queued records:

```lua
local p=game:GetService("Players").LocalPlayer
local b=p.PlayerGui:FindFirstChild("VexedBVSBridge")
if b then b.Control:Invoke("stop") end
```

The session manifest and all raw parts are available for private retrieval after play. The raw parts include binary chunks, so a partial derived bytecode cache can be reconstructed offline. Captures do not upload themselves to a public destination. No private server code is obtained and no server acceptance is claimed.

## Checks

```bash
python roblox-tools/bvs-collector/build.py
luau-compile roblox-tools/bvs-collector-v1.0.0.lua >/dev/null
python roblox-tools/bvs-collector/tests/run_tests.py --luau /path/to/luau
```

Tests cover wrong-game isolation, broad bounded discovery, zero gameplay/file writes, no render-tree reads, replay/acknowledgement, fragmentation, bytecode framing, chat/text-entry exclusion, native-export gating and stop/drain cleanup. Windows tests exercise durable row storage, restart cursors, binary assembly/checksums, duplicate liveness and separation from the Ink protocol. Live saving was verified in the current Birmingham client on 2026-12-05: the local saver receipt advanced to 1,635 records and the in-game acknowledgement agreed. This validates the transport; it does not mean all discovery or bytecode exports are complete. Bootstrap regression coverage also checks separate global environments, duplicate prevention, session validation and stop/drain through the local bridge.
