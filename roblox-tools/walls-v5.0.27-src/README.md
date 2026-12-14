# Walls Hub v5.0.27-rc28 — maintained source

This is the editable, ordered Luau source for the published Walls hub. The single-file `walls-hub-v5.0.27-rc28.lua` remains the runtime artifact for Potassium and the stable autoexec loader.

The nine modules are byte-for-byte slices of the production script, split only at stable section boundaries. They are **concatenated**, not dynamically imported: no globals, local variable scopes, input bindings or runtime execution semantics have been changed.

## Build and check

```bash
python3 roblox-tools/walls-v5.0.27-src/build.py --check
python3 roblox-tools/walls-v5.0.27-src/build.py --output /tmp/walls-hub.lua
```

The build checks exact byte size and the Git blob SHA-1 in `manifest.json`, then errors if any module has drifted. To make a new release, increment the version, rebuild and review the expected artifact digest, compile with the official Luau compiler, run the Potassium compiler check, then promote the pinned immutable commit in `walls-current.json`. Preserve previous release files and validated settings schema.

**Release safety:** do not run this tool in Roblox or alter game state. Do not edit the autoexec file unless explicitly changing the bootstrap. Avoid copying old source modules over the new release: this directory is the baseline for subsequent work.

The new Sector Compass lives in `70_ui_sector_compass_and_keybinds.lua`. It uses only the live `ReplicatedStorage.Chunk` metadata and explicitly avoids claiming a global map or unknown biomes.
