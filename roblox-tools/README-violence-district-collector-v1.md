# Violence District client collector v1.0.0

This is the first investigation step for a possible permanent 3% haste modifier. It does not grant haste or establish that the server will accept a movement change.

## Run

Join Violence District with Potassium attached, preferably during an active round, and execute:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/main/roblox-tools/violence-district-collector-v1.lua"))()
```

Play normally for 90 seconds, including some walking and sprinting. If an ordinary haste effect happens during that time, it will help the comparison. Wait for **Capture saved**, then tell ChatGPT you are done. Keep the PC on for retrieval.

The single output file is named `VD_CAPTURE_v<place-version>_<UTC-date>_<UTC-time>_<random>.jsonl` in the executor workspace. The collector only starts in universe `6739698191` or its verified entry place `93978595733734`.

## Capture contents

- Exact client-accessible script bytecode, losslessly Base64 encoded, with lengths and Adler-32 checksums. Identical programs share one bytecode record; checksum collisions are checked by comparing the complete bytes.
- Movement script and configuration inventory, with haste, speed, sprint, stamina, modifier and status names prioritised.
- Local humanoid speed, measured horizontal displacement per second, velocity, movement state and relevant local attributes and values at approximately half-second intervals. Respawns reset the displacement baseline.
- Additional discovery passes during the recording, allowing scripts loaded later in a round to be captured.
- An explicit completion summary with failures, missing code, discovery limits and sample counts.

The collector does not decompile, read script Source, execute game modules, invoke game remotes, hook game functions, change movement properties or install auto-execution. It does not read executor settings, credentials, chat text or the clipboard. It writes a local file and shows progress notifications; its body makes no network requests.

The 90-second budget is cooperative. An executor API call that blocks cannot be interrupted by Lua. Discovery is bounded per pass; inaccessible scripts and server-only code cannot be recovered by this collector. Captured values are client observations and do not alone prove server authority or saved effects.

## Retrieval

The separate pickup workflow is designed to retrieve only files matching this collector's exact filename and header schema from known Potassium workspace locations. Raw captures belong in the owner's explicitly approved private destination. No GitHub token or upload credential is embedded in the public loader. Until that transfer is approved and verified, the capture remains local.

## Validation

```bash
python roblox-tools/violence-district-collector-tests/run_collector_tests.py --luau /path/to/luau
```

The simulated Luau checks cover binary integrity, padding, checksum collisions, duplicates, excluded roots, missing APIs, storage errors, inventory fallback, cooperative deadlines, repeated execution, 90-second sampling, false attribute/value preservation, late-loaded code and respawns. An in-game capture is still required to verify this game's actual script accessibility and movement structure.
