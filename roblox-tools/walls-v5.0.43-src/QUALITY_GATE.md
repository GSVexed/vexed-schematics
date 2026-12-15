# Walls Hub RC44 — Mineable Ore Truth and Lifecycles

RC43's default OreNode recogniser accepted `GoldRock` in ordinary decorations even without mining evidence, generic resource objects, and "Mineable"/"Harvestable" tags shared with non-ore props. Its records only required Parent, so a mined-out or moved resource could retain a marker. A model's invisible PrimaryPart could also position a label in empty space.

## Binding requirements
1. No OreNode marker for a plain `GoldRock` under Decorations with no tag, typed material, ore-specific folder or mining prompt.
2. No OreNode marker for `Tree`, `ResourceNode`, `Crate`, "Store", "Explore", or "Harvest Wood" from generic resources or nonmining prompts.
3. Preserve real ore evidence: OreNode and mineral node names/tags, typed OreType, ore-specific collection names, named CopperOre, mineable GoldRock, active "Mine" and "Harvest Copper" prompts.
4. Existing `Deposit_d3` with OreType and named ore-deposit records remain DrillDeposit. Do NOT change the drill-deposit icon range or grouping.
5. Suppress a depleted or unavailable ore node immediately, retain its record to reappear when the game marks it mineable again, without requiring a new spawn event.
6. Purge records removed from Workspace, even if they still have a Parent in another Roblox service, and detect stale removed source/visual descendants.
7. Show an ore node only if a visible physical BasePart exists (respect Transparency and LocalTransparencyModifier); anchor its label to that mesh rather than the invisible model pivot. Preserve full model outlines.
8. Per-cycle geometry/source reconstruction is budgeted; clearing disabled OreNode filters promptly does not trigger a full Workspace scan.
9. Recover both tagged and broad scanner active flags after malformed streamed Instance errors.
10. Export bounded diagnostic counters: state-suppression events, currently suppressed, unverified, out-of-Workspace, invalidations and reasons, source revalidations and scan errors.

## Test gate
- Reassemble nine Lua source fragments byte-for-byte; verify immutable commit and Git blob SHA.
- Compile entire hub and stable loader with official Luau.
- Execute production ore classifier, prompt recogniser, node-state and physical-anchor functions under mocked Roblox Instances, including false positives and true deposits.
- Execute mocked updateOreVisual for depleted/recovered/removed/visible cases, and verify actual visible mesh becomes the label Adornee.
- Run cross-feature suite to ensure aim, faction, ESP and input controls unchanged.
- Validate pin/rollback and PC launcher identity if release promoted.

**Important:** source and synthetic tests cannot prove how every live Walls ore instance is represented. Live marker reports and screenshots are still meaningful evidence. Never claim 100% verified real-world mineable nodes without gameplay acceptance.
