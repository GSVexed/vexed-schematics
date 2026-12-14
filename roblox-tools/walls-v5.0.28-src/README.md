# Walls Hub v5.0.28-rc29 — maintained source

Nine ordered Luau source modules concatenate byte-for-byte into `roblox-tools/walls-hub-v5.0.28-rc29.lua`. `manifest.json` records the exact module lengths and Git blob SHA-1.

## Verify

```bash
python3 roblox-tools/walls-v5.0.28-src/build.py --check
python3 roblox-tools/walls-v5.0.28-src/build.py --output /tmp/walls-hub.lua
```

This build retires the floating sector compass without deleting four-way biome/ Ashlands data (Utility > Sector neighbours > COPY), adds player-only prefire through cover without wall-penetrating shots, and tightens terminal player death and corpse isolation for aim and ESP. Preserve older releases for rollback.
