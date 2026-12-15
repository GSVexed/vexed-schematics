# Walls Hub RC43 — proof-driven reliability acceptance
Release candidate: `5.0.42-rc43`, universe `10771328092`.
Baseline: RC42 (`5.0.41-rc42`) remains an immutable rollback.
No shot remote, player rig, inventory, native server interaction or collision mutation is added.

## Confirmed bug and fix

The 48-stud urgent ESP lane previously considered a model "covered" only if BOTH a Highlight and a fallback ring existed. Player/world display logic intentionally permits an outline OR backup ring. Repeated false gaps could trigger an expensive repeated classification/repair loop even with a working outline. The reconcile worker also incorrectly treated a fallback-only model as missing just because Highlight allocation failed.

**New contract:** either validated indicator counts as covered. Both missing -> queued. Neither indicator may imply server object visibility beyond local replication. Test every boolean combination, plus a stale/deleted marker.

## CPU and fairness contract

Previously the world visual scheduler enumerated and sorted every due world actor every 120ms. Now the schedule enumerates once, sorts only close threats and gives a rotating share of capacity to far objects. The explicit frame budget from RC42 still applies (82 normal / 34 under frame pressure). Native nearby threats remain independently checked via the 48-stud uncapped physics lane.

Offline acceptance:
- Planned jobs never exceed the frame budget and are never duplicated within a frame.
- Close threats take most slots when present; distant actors still receive at least 20% of slots while the system is busy.
- Distant actors are reached by rotation rather than restarting at the beginning after each frame.
- Zero, one, full, overfull, missing-model and mixed threat cases all work.
- Benchmark against RC42's prior full-list sort at 12,000 due actors and 32 repetitions, report observed timing rather than inventing a native FPS improvement.
- Validate byte-for-byte source assembly and official Luau compile, including startup scripts.
- Confirm *actual* Windows Potassium file, single launcher and immutable versioned fallback if promoted.

## Structural acceptance (not a live-play claim)
- All nine module hashes and assembled monolith match pinned manifest.
- Native Highlight ceiling, ESP backup, death/corpse isolation, friendly exclusions, menu/focus guards and scoped player-intent behavior are preserved.
- Aim input circuit breaker and bounded search are unchanged from RC42.
- All error-boundaries in previous release remain present.
- Self-reported hub health is structural; only server-side hit records could prove real accuracy.

## Genuine live acceptance still required
- Fresh join in both lobby and sector; no duplicate UI or old-version loader.
- Character death/respawn and stream-out/stream-in during PvP.
- Real players scoped from a distance and switching targets under cover.
- Moving/strafe shots with native weapon hit evidence; no claim of a confirmed hit from camera alignment.
- Native 48-stud zombie coverage in a dense high-value sector; check both-ring, outline-only and fallback-only observations.
- Ore material names, ore-toggle settings after rejoin, freecam/Alt inventory, UI hotkeys and mount transitions.
- At least one extended match with screenshots or exported diagnostic snapshots and no persistent rising error counts.

If any live check fails, retain RC42 and fix the actual mechanism rather than changing arbitrary aim strength.
