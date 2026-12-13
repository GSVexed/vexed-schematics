# Walls Hub 5.0.4-rc5 — all available players, no arbitrary ESP range

This release removes every configured stud-distance cutoff that used to suppress client-replicated player ESP and name tags. A stored playerRange of 0 means unlimited. The Visuals tab says "ALL REPLICATED / NO LIMIT" rather than offering a range slider. The predicate accepts finite nonnegative distances regardless of magnitude when its range is zero; for world/mob objects, positive ranges still behave as before.

Player labels use BillboardGui.MaxDistance = 0, which Roblox documents as infinite range. Player outlines remain highest-priority in the bounded client-side Highlight allocator. The fallback body-root lookup handles atypical nested custom rigs while rejecting equipment, armour, accessories and tools. Diagnostics report no cap, but distinguish character not replicated, body/root not replicated, dead/retired, and missing outlines.

Ore Finder is unaffected (Right Ctrl; separate deposits/nodes/labels/range). Menu remains Backquote and Right Shift.

Limit: client-side ESP cannot label truly unreplicated/server-only locations; rendered far-distance LOD stand-ins may not have a full Player.Character BasePart available to a local Lua script. Runtime acceptance is still necessary to confirm the real Walls game models.
