# Walls 5.0.35-rc36 — urgent nearby zombie ESP reliability
- RC35 bug: initialWorldScan referenced watchActorAttributes before local declaration, so it never installed watchers in that pass.
- RC35 bug: GetPartBoundsInRadius(130) capped at 260 often filled with terrain/buildings. Live diagnostics observed 280/435 and 29/33 saturated passes.
- New small-radius 48 stud spatial query MaxParts=0 (uncapped), runs ~0.18s, backs off to ~0.28–0.35 under pressure.
- New separate priority NPC queue (up to 24/12 models per 0.045s), which reclassifies and immediately draws a hostile while still nearby; includes late Humanoid/head/metadata stream-in and registered NPCs.
- Metadata watcher forward declaration fixed; watches recognized view/NPC models before health/species arrives.
- Per-lane counters in debugEspReliability and debugRuntimeHealth.
- Preserves full-range replicated ESP, native character collisions, aim, corpse guards, camera, settings, and native summon logic.
- Requires live Potassium loadstring test plus smoke startup before promotion, as RC32–34 passed upstream Luau but failed Potassium's 200-register ceiling.
