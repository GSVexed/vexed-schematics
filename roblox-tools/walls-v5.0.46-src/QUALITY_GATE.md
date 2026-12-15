# Walls RC47 — independently controlled hostile ESP (live bug)

## Reproduction and root cause
On 2026-12-15 the running RC46 client had valid alive, registered bison/deer/rabbit in Workspace.WildlifeViews with `Hostile PvE=true` but no outline or backup ring. The direct runtime audit showed `World ESP=false` and Hostile PvE=true, after Z had been assigned to toggle World ESP. Six world and ESP workflows treated World ESP as a prerequisite for hostile indicators, including urgent detection, visual updates and the reconciliation worker. This violates the user's requirement that enemies remain highlighted even when world loot markers are disabled.

## RC47 behaviour contract
- `World objects / loot` (Z) controls only corpses, sleeping bags, airdrops and their world labels.
- `Hostiles (independent)` governs zombies, wolves, animals, elites and bosses even when World objects/loot is OFF.
- Player ESP, names and full replicated-sector distance do not change.
- Ore finder remains independent on E and retains the exact RC46 ore implementation.
- Existing wildlife death event fix, gun/bow/spear HUD isolation, freecam handoff and loader checks retained.
- No extra physics, aim shot modification, remote calls, native character transparency changes or collision manipulation.
- Dedicated predicate `U.worldVisualCategoryEnabled` must pass table cases for every category / toggle combination.
- Source gate must ensure no lingering `cfg.visuals.worldESP~=false and cfg.visuals.hostiles~=false` in urgent/retry/render loops, and `setWorldESP(false)` never clears an enabled mob.
- Preserve immutable RC46 and RC45 rollback, compile Luau and run synthetic plus existing multi-feature regressions.

## In-game acceptance
With World objects/loot OFF and Hostiles ON, physical living mobs must have a Highlight or ring in full replicated Workspace and remain targetable; World objects must be hidden. Hostiles OFF must hide creatures even if World objects ON. Test after rejoin plus Z hotkey during a live encounter. Player and ore markers unaffected. No claim of perfect server hit registration.
