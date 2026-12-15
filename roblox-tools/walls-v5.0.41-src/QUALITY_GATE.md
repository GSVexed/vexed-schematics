# Walls Hub RC42 systemwide reliability gate

**Immutable candidate:** 5.0.41-rc42 | universe 10771328092 | source assembled from nine numbered Luau modules.

## What changed and why

| Subsystem | Specific failure mode addressed | Verification |
|---|---|---|
| Startup and cleanup | A thrown callback could terminate scanning; partial boot could leave extra listeners | Structural and fault-injection fixtures; Luau compile; live reload still needed |
| Factions and allies | Same faction IDs could be eclipsed by different squad metadata; roster Text changes were stale; DisplayName collisions made aliases ambiguous | Faction identity / unique-name behavioral tests |
| Camera, RMB, input | An aim lookup exception could repeat every render frame; Alt could toggle freecam during inventory | Error isolation and Alt gesture fixture; full in-game transitions still needed |
| Firearms and projectiles | Wrong-target acquisition and excess raycasts; keep prior calibrated gun, spear and bow math unchanged | Broad-phase/root-gate tests; integrated aiming still unverified |
| Players and zombies ESP | One failing model could kill an urgent queue; giant refresh bursts; repeated first-N retries starved remote mobs | Scheduler invariants, work-budget tests, bounded recovery; live streaming still needed |
| Native Highlight slots | Roblox and hub compete for a shared 255-slot limit | RC41 dynamic native quota retained; quota edge fixtures |
| Ore deposits | A failed broad scan could remain permanently active; one bad ore could kill the update worker | Error path and queue isolation; filter/default invariants |
| UI, keys and persistence | A debug copy triggered duplicate uncapped physics queries; misplaced cursor/hotkey interactions | Lightweight system diagnostic and keybind assertions; device testing needed |
| Sector compass / wolf mount | Avoid server-side transitions and extra mount requests | Read-only/source guard; native eligibility remains game-controlled |
| Deployment | GitHub raw main sometimes serves stale releases | Immutable loader fallback, Luau compiler, atomic PC installation, single-active-launcher verification |

## Automated gates

1. Source manifest **must** reproduce the monolithic Luau file byte-for-byte and match its Git blob SHA.
2. Official Luau must compile all nine modules as assembled, the stable loader and the autoexec bootstrap.
3. Pure behavior fixtures cover input handling, targeting, faction identity, batch budgets, ore hotkey behavior, streaming and highlight caps, with a stress run over boundary values.
4. Static gates verify all key exception boundaries, no new firing remotes or collision mutators, bounded retries, unloaded listeners and rollback ordering.
5. PC install must verify the exact launcher bytes, one active Walls launcher and immutable candidate reachability without touching a running game.
6. **Live acceptance remains separate:** test fresh join, lobby->sector, 30+ minute match, aim at peeking and strafing players, far snipers, early zombies, player ESP after respawn, mount/freecam handoff, input focus and save/rejoin. Server-confirmed hit registration cannot be inferred from camera LOCK.

## Release principles

- RC41 is the stable rollback; retain RC40/RC39/RC38/etc for recovery.
- No silent automatic gameplay action when the executor's input route is failing.
- A passed Luau compilation is **not** a passed PvP or ESP live test.
- An entity that has not replicated to the client cannot be invented by ESP.
- Never promote an uncompiled candidate or describe unobserved game behavior as verified.
