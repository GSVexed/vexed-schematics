# Violence District background match collector v2.0.1

Execute once after spawning into a live Ranked round, before starting Kali Hub:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/main/roblox-tools/violence-district-match-collector-v2.0.1.lua"))()
```

Play normally. The collector has no menu, overlay, notifications or popups. It does not decompile in-game. It writes local files and only prints a final success or storage error to the executor console. The loader returns immediately while recording continues in the background.

After you finish playing, tell ChatGPT **finished**. The approved private Windows runner pickup reconstructs and verifies all numbered parts. Keep the PC available for that pickup; do not remove the collector files from the executor workspace.

## Lifetime and recovery

The collector arms after observing `RankedMode=true`, `RankedState=Live`, a local character and no pre-existing death/escape flags. It then watches final death, escape, completed/cancelled match or a changed Ranked match ID. A terminal signal must remain present for six seconds before finalization. Hooking, being downed, temporary stuns, character disappearance and loading transitions alone do not stop it. A final bytecode chunk already being exported is allowed to finish before the files are closed.

There is no two-minute, 90-second or other match-duration cutoff. Runtime observation continues independently of code discovery. Data is streamed to numbered JSONL files of approximately 2 MiB, normally flushed at least every half second. Primary and backup manifests are checkpointed every five seconds and list the exact saved prefix of each part with byte counts, record counts and Adler-32 checksums. The final manifest has `complete=true` and a terminal summary.

If Roblox closes, a teleport destroys the Lua environment, storage fails or the match signals never arrive, existing verified checkpoints can still be retrieved. A recovered checkpoint is explicitly labelled incomplete. Abrupt termination may lose data since the latest checkpoint; disk capacity and executor APIs still impose physical limits. The capture never deletes older parts to keep a rolling buffer.

If automatic completion has not occurred after leaving the match, an optional executor-only recovery command is available:

```lua
getgenv().VEXED_VD_MATCH_CAPTURE.stop()
```

This writes a `manual_stop` summary; it is not proof of a complete match. Running the main loader again while it is already active returns the existing capture rather than adding duplicate observers.

## Collected evidence

- All discovered, readable game LocalScripts, ModuleScripts and client-context Scripts under the replicated game, local player, starter and Workspace roots. Native inventory APIs and continuing tree passes complement listeners for newly loaded instances. Empty/unavailable scripts are recorded and retried on later passes. Server-only scripts cannot be recovered.
- A broad instance hierarchy and attribute inventory across these roots, with position/size/facing for parts. New and removed instances are logged.
- Detailed object state and attribute changes for generators, pallets, vaults/windows, exits, hooks, traps, Twist of Fate, characters and NPC candidates. Generator `RepairProgress`, hook/carry flags and tagged objects are included when present.
- Local and other-player movement, positions, facing, health, animation tracks, attributes and root attributes. Sampling becomes more frequent during aiming, trapped states, visible checks and recent game action input.
- Existing skill-check/minigame GUI geometry, rotations, colours, visible text and attributes at up to 30 observations per second while visible, including matching panels nested inside other game GUI. No GUI is created or modified.
- Only relevant game action input timestamps, including remapped aim/fire/skill-check bindings. Text-box input is excluded. No clipboard or general key logging is used.
- Passive received events under the game's replicated Remotes folder, plus camera FOV, zoom settings and match transitions. No remotes are fired or intercepted.
- Coverage counters, read failures, observer errors and any bounded-detail limits. Live object subscriptions are capped at 4,096; individual GUI frames at 128 nodes; nested remote argument tables at three levels/64 entries. These limits are reported and do not stop match recording.

The export is marked `kali_assisted_expected=true` because this investigation is intended to run alongside Kali Hub. Observations made while another assistance script is active are not an unmodified gameplay baseline. Game module bytecode is saved without executing those modules. The collector does not read Source, use a decompiler, inspect executor globals for keys, change gameplay properties, synthesize inputs, create a hub or install auto-execution.

## File protocol

The file prefix is `VD_MATCH_v2_<place-version>_<UTC-date>_<UTC-time>_<random>`.

| File | Purpose |
| --- | --- |
| `<prefix>_p000001.jsonl`, subsequent numbered parts | Ordered records with monotonically increasing `seq` |
| `<prefix>_manifest.json` | Primary checkpoint/final manifest |
| `<prefix>_manifest.backup.json` | Separately written recovery checkpoint |

The record schema is `VD_MATCH_CLIENT_CAPTURE_V2`; manifest schema is `VD_MATCH_CAPTURE_MANIFEST_V2`. Each `program` record declares `byte_length`, `adler32` and `chunks`. Its ordered `program_chunk` records each encode a separate raw slice in Base64; decode the slices individually before concatenating them. Identical bytes share a program ID. Adler collisions are resolved by exact byte comparison. A bounded in-memory dedup cache stops retaining new byte strings after 8 MiB but does not stop exporting additional programs.

The private pickup validates filenames and part order, rejects path traversal and reparse points, verifies every checkpointed byte prefix and checksum, checks the merged header/record count/summary and calculates SHA-256. It then transfers a gzip-compressed reconstruction through an isolated branch of the explicitly approved private repository. Raw capture contents do not enter workflow logs or the public script repository.

## Validation

```bash
python roblox-tools/violence-district-collector-v2/build.py
python roblox-tools/violence-district-collector-v2/tests/run_tests.py --luau /path/to/luau
```

Tests execute the bundled collector with mocked Roblox signals and storage, simulate lifecycle progression beyond one hour, and exercise full background recording, stable/flickering end flags, hooking, character changes, late/temporarily unreadable scripts, alternate bindings, GUI checks, passive feedback, hook/trap inventory, listener cleanup and storage failure. Independent Python verification checks the written JSON, record sequence, manifests, per-part checksums, exact binary Base64 reconstruction, deduplication and checksum collisions.

The private Windows workflow also has an isolated synthetic multi-part pickup self-test. These checks verify the collector and transfer protocol. Actual Ranked runtime compatibility and feature-specific coverage still depend on the match played. A single match cannot expose server-only logic, unstreamed objects or events that never occur.

## JSON compatibility fix in 2.0.1

Captured records are normalized before Roblox JSON encoding: non-finite numeric components, invalid UTF-8, mixed/sparse tables, cyclic references and unsupported value types receive explicit serializable representations. Correction counts are included in coverage. Base64 bytecode is preserved in full. Regression tests include non-finite model bounds and invalid text that previously stopped the recorder before its first movement sample.

The writer also creates each part with real data rather than an empty-file write. Failure messages now include their exact stage and reason. Live compatibility probes confirmed that native JSON with ordinary values and both empty/nonempty writes work in Potassium; the reported failure arose while encoding captured game data.
