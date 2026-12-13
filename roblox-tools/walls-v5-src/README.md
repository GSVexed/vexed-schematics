# Vexed Walls Hub 5.0.0-rc1

This is the modular, pinned release candidate of Vexed Walls Hub.

## Source and reproducible build

The files in this directory form an ordered concatenation, defined by [manifest.json](manifest.json). Concatenating the exact UTF-8 bytes from the manifest recreates `../walls-hub-v5.0.0-rc1.lua` without a runtime dependency on separate modules. This preserves a one-line loader and Potassium auto-execute support.

The manifest contains the exact bundled byte length and Git blob SHA-1. The release candidate is pinned to source commit `8a3041da2e7ce0c21ebdbb108e6e0ec8fadd168a`. The preceding known-good stable release, v4.1.79, remains a loader fallback and on-PC backup.

## Modules

- `00_bootstrap.lua`: game guard, runtime config, initial state.
- `10_relationships.lua`: alliances, faction state, passive mount observation.
- `20_entities.lua`: player and NPC identity, shared registry, life-cycle handling, streaming.
- `22_weapons_and_ballistics.lua`: active equipment, firearm/projectile profiles, observations and prediction.
- `24_target_selection.lua`: alive-target eligibility and head prioritization.
- `30_esp_and_discovery.lua`: player-first outlines, emergency dots, streaming rescans, coverage and reconciliation.
- `40_compatibility.lua`: retired network aim hook compatibility stub.
- `50_visible_aim.lua`: RMB aiming via native look input and interaction mode trace.
- `60_camera.lua`: freecam, zoom, FOV, mounted third-person and recovery.
- `70_user_interface.lua`: compact menu, settings and opt-in diagnostic export.
- `80_health_and_cleanup.lua`: health checks, runtime reports, cleanup.

## Verification

The ChatGPT PC Lab workflow `walls-v5-rc-validate.yml` rebuilds the release from all modules, compares exact bytes and the Git blob SHA-1, compiles the assembled source and both launchers with official Luau, and executes four actual-function unit-test suites for entity registry, ESP priority, weapon/input mode invariants, and adaptive scan cadence.

The tests exercise simulated component behavior and are **not** proof of real gameplay accuracy or server replication behavior.

## In-game diagnostics

Open the hub's Utility page and choose **COPY DIAGNOSTICS**. This action requires clipboard support; it does not upload anything by itself. The report includes a registry overview, ESP coverage, interaction mode, and frame/discovery performance.

Runtime methods are also available when the executor supports console access:

- `getgenv().VEXED_WALLS_HUB:debugEntityRegistry(450)`
- `getgenv().VEXED_WALLS_HUB:debugEspCoverage(450)`
- `getgenv().VEXED_WALLS_HUB:debugInteractionMode()`
- `getgenv().VEXED_WALLS_HUB:debugRuntimeHealth()`

## Live acceptance gates

A real Walls session must still verify: nearby living zombies and fully replicated players showing ESP; dead targets immediately losing ESP and aim eligibility; scopes retaining firearm head alignment; spear and bow prediction (including the native wolf third-person camera); repair hammers leaving native building input unchanged; no stuck pointer, camera, or UI overlays after respawn; and no measurable long-session freezes.

A client cannot guarantee an outline for an actor not replicated to the client by Roblox. The in-game coverage diagnostics can distinguish some missing allocations and model availability but cannot directly confirm GPU rendering success.

Do not label this candidate `5.0.0` stable until those gameplay gates have been checked.
