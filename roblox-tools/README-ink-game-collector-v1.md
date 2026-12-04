# Ink Game background collector v1.0.1

Run once in Ink Game's lobby, then play normally:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/main/roblox-tools/ink-game-collector-v1.0.1.lua"))()
```

For a clean baseline, start with this collector and play without other hubs. The complete self-contained file can also be pasted directly into the executor.

This is the recording stage for a new hub. It starts a background capture, prints one startup status in the executor console and creates no menu. It captures bytecode without decompiling or reading Source during play. It neither executes game modules nor fires game remotes or synthesizes game inputs.

The universe guard is `7008097940`. The collector returns immediately in other games. It does not install an autoexec file. It saves its own continuation code as `INK_COLLECTOR_CODE_v1.0.1.lua` in the executor workspace. When local file reads and `queue_on_teleport` are available, it queues that local Ink-only code for the next teleport and joins the next segment to the same session. It makes no HTTP requests. Missing/failed continuation support is printed explicitly; in that case, run the collector again after teleporting. Teleport execution still depends on the executor attaching in the destination.

## Breadth and precision

| Evidence | Capture behavior |
| --- | --- |
| Accessible client code | LocalScripts, ModuleScripts and client-context Scripts found through replicated/player/starter/workspace trees and available native script inventories. Bytecode is saved in exact binary chunks and retried after temporary failures. Discovery continues throughout play. |
| Game structure | Initial hierarchy, class, parent, attributes, values, tags, relevant asset IDs, part geometry and GUI text/geometry. Continuing passes record changes and discover new objects. |
| Broad state changes | Attribute/value changes on up to 8,192 observed instances; HUD text and visibility changes; tool states; animation starts; sound play/stop/end metadata. No sound recordings or voice/chat contents. |
| QTE/duel timing | Up to 60 samples per second of changed visible QTE geometry, key text, rotations, transparency, colours, images, strokes and gradients. Open/close records and relevant key down/up timestamps share a clock. Both named QTE containers and a key-plus-ring fallback are supported. |
| Movement | Local position, velocity, facing, health, animations and attributes at 10 Hz normally and up to 30 Hz during a visible QTE. Other player motion/health at 2 Hz. |
| Round context | Replicated, Workspace and local-player attributes on change, sampled at 2 Hz; camera context and an available server-time sample at 1 Hz. |
| Received feedback | Passive RemoteEvent/UnreliableRemoteEvent observations in replicated game data, excluding chat paths. Bounded argument tables and binary buffer representations are included. |
| Coverage | Script discovery/export/failure counts, scans, QTE samples, observer errors, missing APIs, limits and callback timing. |

The collector prioritizes readable script discovery and QTE timing. Bytecode exports are paced more slowly during QTEs. The general hierarchy is periodically refreshed; arbitrary world properties are not recorded every render frame. The initial scan may take time on large places.

**A client recording cannot be a complete recording of the whole game.** It cannot retrieve server-only scripts/state, objects never replicated to the client, rounds/items/powers never encountered, or every intermediate physics/network state. QTE recognition is a broad first-pass detector, not yet validated against a live Ink Game session. An unknown prompt can still be missed. General instance observers are capped at 8,192, categorized live world subscriptions at 4,096, and a QTE sample at 256 GUI nodes. Limits and read failures are reported. Remote tables are limited to three levels and 64 items; binary remote buffers to 65,536 bytes. These limits do not stop the overall recording. Server-only success checks cannot be inferred solely from a client animation.

## Lifetime, storage and recovery

Recording starts in the lobby and continues through death, respawn, spectating and all rounds while the current client environment remains active. It has no short duration cutoff or rolling overwrite. Checkpoints are saved every five seconds with separate primary/backup manifests. Numbered JSONL parts are about 2 MiB and normally flush within half a second. Parts list exact saved byte prefixes, record counts and Adler-32 checksums.

Each teleport creates a separate session segment. A teleport attempt saves a checkpoint and does not stop the old environment, so a failed teleport does not disable recording. A checkpoint recovered after VM destruction is honestly marked incomplete. A closed segment does not prove that a whole match was observed. A crash can lose records since the last checkpoint.

File names begin `INK_CAPTURE_v1_<place-version>_<session-id>_s<segment>`. Old recordings are preserved. Storage failures stop the recorder with an explicit console error. Disk capacity, executor APIs, frame rate and teleport behavior impose physical limits.

After a match, tell ChatGPT **finished**. Keep the executor files and PC available. The approved private runner pickup selects the newest session, retrieves all available segments, verifies checksums and reports missing segments. It transfers capture contents through the existing private repository, with no raw capture data in workflow logs. Retrieval starts when requested; the collector itself saves locally throughout the match.

Optional console controls:

```lua
getgenv().VEXED_INK_CAPTURE.checkpoint()
getgenv().VEXED_INK_CAPTURE.stop()
```

Stop closes the current segment and writes a marker preventing the queued continuation from restarting that same session. Manually re-executing after stop starts a fresh session. Duplicate execution while recording returns the current recorder and installs no second observers.

## Validation

```bash
python roblox-tools/ink-game-collector-v1/build.py
luau-compile roblox-tools/ink-game-collector-v1.0.1.lua >/dev/null
python roblox-tools/ink-game-collector-v1/tests/run_tests.py --luau /path/to/luau
```

Tests execute the actual bundled collector with Roblox/storage/signal mocks and independently validate written JSON, exact binary Base64 recovery, checksum collisions/deduplication, sequence order, manifest totals and final summaries. Scenarios include hidden/renamed prompts, ordinary ability keys, processed QTE inputs, general UI/value changes, text-box exclusion, late-loaded/unreadable scripts, death/respawn, a two-hour clock progression, failed teleports, an actual local-code continuation in a fresh mock environment, stop-marker enforcement, listener cleanup and storage/queue/serialization failures. These are local protocol/runtime tests; they do not establish live game compatibility or a particular hub feature's success.

## Changes in 1.0.1

Fixed native ColorSequence keypoints (which have no Envelope field), explicit nil returns after unsupported property reads, and per-instance scan isolation. The focused regression uses strict native-like property errors and both gradient sequence types. Round values receive a priority scan and explicit delta snapshots. Template assets retain their full inventory but no longer consume live spatial subscriptions. Teleport continuation waits for place loading, and the loader waits briefly for the local player. Loading this version cleanly closes an older running recorder before starting.
