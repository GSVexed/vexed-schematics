# Violence District Hub 2.0.0-rc.49

## Auto-parry overhaul

rc.49 rebuilds the Parrying Dagger helper around imminent-hit timing rather than a fixed attack-age window.

- Scans every eligible killer and selects the most imminent threat instead of the nearest player.
- Uses relative motion between the killer and survivor, so running away no longer looks like the killer is closing at full speed.
- Uses local network ping plus measured jitter to adapt the reaction budget while keeping it bounded.
- Predicts fast lunges before they enter static melee reach, while rejecting distant early swings.
- Uses adaptive facing checks and obstruction checks to reduce false triggers.
- Rejects stale recovery frames and supports genuine animation-track replays.
- Captures the native Parrying Dagger controller through both readiness and parry calls.
- Rechecks native readiness immediately before dispatch.
- Cancels queued native parries on focus loss, menu/input blocks, round end, character change, or tool change.
- Replaces permanent lockout after malformed cooldown feedback with a bounded uncertainty window and recovery.
- Adds richer diagnostics for impact ETA, lead budget, facing, closing speed, ping, jitter, route and outcome.

## Validation

The release gate compiles all hub modules and generated artifacts with pinned official Luau, runs dedicated rc.49 parry regression cases, and runs the complete generated bundle through deterministic Roblox fixtures.

Fixture validation is not a claim about live server timing or a guarantee that every future game update will preserve current animation/remotes.
