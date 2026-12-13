# Walls Hub v5.0.6-rc7 — ALL replicated ESP, no distance cap

Every ESP class—players, zombies, wildlife, bosses, elite mobs, sleeping bags, airdrops, ore nodes and drill deposits—uses zero as its unlimited-distance policy. Zero is **not** a zero-stud radius: it means any finite distance for an actual client-replicated instance. It does **not** cause Roblox to replicate objects that only exist on the server or guarantee outlines beyond Roblox rendering limits.

- World and ore saved ranges migrate to zero at settingsRevision 24. Old saved radius sliders/presets cannot reintroduce the former 2,500/20,000-stud limits.
- Player, world, hostile and ore BillboardGui names use MaxDistance=0 (unlimited). Individual label switches remain optional.
- All world ESP categories use the freecam camera position when freecam is active, avoiding misleading viewer-relative range checks.
- Nearby threat rescue physics stays 130 and 480 studs; this is an additional **local rescue** strategy, not a cap on ESP discovery or drawing.
- Creature view folders rotate in bounded groups instead of always scanning only the first twelve, so all streamed section folders are eventually revisited.
- Ore Finder toggle-off now cleans up its actual canonical record visuals instead of referencing an undefined variable.
- Rendering remains priority-aware and capped (up to 200 hub Highlight objects, 30 ore outlines) to prevent frame spikes. Objects that cannot obtain a Highlight can still have their enabled name tags; emergency markers are no longer limited to 165 studs.
- E toggles Ore Finder; ` and Right Shift toggle the menu; Z toggles World ESP. All user category filters and the aim helper remain unchanged.

Before installation, verify the byte-perfect modular release, compile using Luau, run all existing regression checks, and confirm controls and unlimited-range semantics. Live tests are still necessary for genuinely unreplicated server-only objects or distant LOD proxies.
