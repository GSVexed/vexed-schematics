# Walls RC46 reliability candidate
## Live evidence
A live PC forensic audit on 2026-12-15 found four zombie Models under Workspace.WildlifeViews, each with valid Species=zombie, AnimalId and 13 body parts, but without ESP or combat target. All were rejected as death=AnimalEvent death. The nearby scanner also counted unrelated animated door and window assemblies as threats, causing tens of thousands of redundant queue events.
## Changes
- Bind AnimalEvent death to a pre-existing registered Instance, not its recycled numeric ID.
- Ignore Alive=false unless a positive alive observation preceded it. Record diagnostic lifecycle counters.
- Exclude scenery AnimationController without anatomical evidence from physical threat queue.
- Throttle urgent close-threat retries, reset immediately on useful late metadata.
- Suppress aim HUD except actual bow/spear RMB use; clear melee stale diagnostic flags; guns use native reticle.
- Restore the right camera subject after respawn, and preserve correct first-person head transparency at end of freecam handoff.
- Preserve RC45 ore validation, ESP fallback rings, faction filtering, native input aim, and settings.
## Acceptance
Full nine-part byte-identical build, official Luau compiler, extracted wildlife death semantics and scenery/retry tests, cross-feature suite. Only then promote loader, preserving RC45 fallback. Live zombie/wolf ESP, target acquisition, ore, freecam, aim HUD, and loading have NOT yet been certified in gameplay.
