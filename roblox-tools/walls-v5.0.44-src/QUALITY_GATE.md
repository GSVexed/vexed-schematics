# Walls Hub RC45 — missing zombie/wolf ESP failure matrix

**Reported live bug:** Zombies and wolves without visible ESP in RC44. An outline-only backup must be perceivable, and a streamed actor with missing Species/Humanoid at first contact must not be discarded permanently.

## Confirmed source-level weaknesses

1. Direct-child Humanoid/AnimationController checks missed nested animated wolf/zombie rigs while models streamed.
2. A physically present Wolf with no Species/Health and no direct rig could be excluded even under a real wildlife view; exact-name fallback now requires a real body part.
3. Body, Muzzle, Snout, Skull and Root part arrivals did not always invalidate classification caches.
4. An urgent model that was unclassified on its first attempt could drop out of the urgent queue entirely without a follow-up retry until another event or survey.
5. Fallback markers were only 7px across; enlarged outlined hollow circle while retaining no-fill design and native Highlight prioritisation.

## Regression/acceptance
- Full nine-module Luau build and blob identity; loader and RC44/older rollback.
- Actual extracted Luau functions, not rewritten approximations, for: exact wolf names, nested creature rigs, world creature classification, potential NPC status, changing anatomy relevance, and bounded urgent retries.
- Simulated models: direct Wolf no Species; nested Wolf Humanoid + Body + Muzzle; numeric zombie inside WildlifeViews; named Zombie with geometry; WolfStatue/WolfPaw; owned/outer-wrapped VIP wolf; corpse/dead player/wolf; late body part spawn; visual coverage OR truth table.
- Cross-feature 6000-case suite unchanged aiming, ore, UI controls, health, factions and camera.
- When a model is present but its metadata is delayed, retries cannot run unbounded per frame; marked/removed/owned models never remain in the queue.
- No collision, shot remote, or server-side mutations. No fabricated entities beyond Workspace replication.

## In-game acceptance still outstanding
- Active close zombies, wolves, new spawn, stream-in after sector travel, rejoin during an encounter, 30-minute high-density section, mounted rider, and Highlight-quota saturation.
- Verify a target has a recognisable outline or fallback ring rather than counting it merely because it exists in a Lua cache.
- Diagnose actual missing examples with debugNearbyThreatGaps(75), debugEspReliability() and debugSystemAudit() and compare with Roblox scene/clip.
- **Live unreplicated monsters cannot be seen by client-side ESP** and server hit registration remains separate.
