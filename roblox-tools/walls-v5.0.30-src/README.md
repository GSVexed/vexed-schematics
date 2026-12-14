# Walls Hub 5.0.30-rc31 — native collisions

Nine Lua fragments concatenate byte-for-byte into the release artifact. Earlier releases remain archived for reference, but the stable loader must not automatically downgrade to an edition with collision modifications.

Removed: all previous character collision override code, related keyboard handling, menu controls, saved settings, status display and shutdown hooks. No current gameplay part collision writes are performed. The settings migration discards the retired key while preserving existing unrelated preferences.

`python3 roblox-tools/walls-v5.0.30-src/build.py --check` verifies exact module lengths and Git blob hash. 

No new major gameplay features were added in this revision.
