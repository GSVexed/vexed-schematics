# Walls Hub 5.0.31-rc32 — no aim at loot bodies

A detected corpse or corpse-looting rig is **never** an aim candidate, even when it retains a Humanoid/Head/positive health or a cached hostile registry entry. Cached aim locks are revalidated independently from discovery. Recognised loot bodies now have a non-combat World ESP category `LootBody` with subdued green outlines and labels, hidden when World ESP is OFF. No extra UI toggles. Native collision behavior preserved.

Diagnostic: `hub:debugCorpseTargetAudit()` is included in Utility COPY DIAGNOSTICS.

This classification covers explicit corpse/dead-body names, parent containers, death-loot attributes/tags and corpse-looting prompts on rigged models. Models with no observable death/loot evidence cannot be guaranteed distinguishable from living targets without in-game evidence. 

The 9 modules concatenate byte-for-byte in manifest order. Use build.py --check and the official Luau compiler to validate. Previous versions remain archived.
