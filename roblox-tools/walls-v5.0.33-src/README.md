# Walls Hub 5.0.33-rc34 — player/mob ESP resilience

- Every confirmed replicated living player keeps their outline **and** a minimal, hollow, faction-coloured fallback ring, independently of Roblox Highlight slots and name-label settings. This marker remains on the player while Player ESP is enabled.
- A brief temporary missing root no longer instantly destroys the player's previous visual; it expires after 1.1 seconds unless valid position data returns.
- Nested Walls creature view containers are scanned fairly up to 6 levels instead of shallow first-child subsets.
- A bounded rolling scan of replicated Workspace actors catches late metadata even when no new descendant arrives.
- Actor AttributeChanged listeners immediately reclassify candidate/view models on NPC/species/hostility changes. Listeners have bounded life and are released on unload.
- Existing Highlights can be pulsed after rig child geometry changes, addressing Roblox desktop renderer invalidation without editing character transparency or armour.
- Missing mob outlines get an independent hollow ring even with normal hostile labels enabled.
- Fixed premature player death detection from an initial false model Alive flag.
- Custom nested player body root fallback uses BFS which skips cosmetic branches rather than truncating long accessory descendant lists.
- Utility diagnostics include debugEspReliability() and the rolling survey state.
- Existing corpse-safe aim, projectile prediction, unrelated ESP and native collision/no-noclip preferences remain intact.

Scope: full **replicated** client-visible section. No client can show server-side unreplicated character positions. Offline tests cannot guarantee perfect behaviour under all live game updates.
