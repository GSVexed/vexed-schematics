# Violence District Hub 2.0.0-rc.46

Teammate outline continuity, earlier defensive pallets, and Riot Shield pickup counterplay.

## Changes

- Player auras retain their normal silhouette and add hollow, always-on-top outlines around visible body parts when a game-owned Highlight targets the same character or global Highlight slots are under pressure. The fallback follows existing parts, has no fill, ignores roots/weapons, uses a 960-edge total budget, and clears on OFF, death, range exit, character replacement and unload. Native game highlights are preserved.
- Pallet motion keeps real displacement samples between replication packets and uses native velocity when it agrees with observed movement. Zero or contradictory stale velocity no longer alternates with each fresh movement packet. Real reversals, stops and corrections still revoke predictions.
- Repeated actual close occupancy can request a defensive drop before the previous timing window. The close defensive response also covers a bounded near-footprint threat even with a stale reversal latch. Native drop-side, obstruction, input, action ownership, rejection recovery and request identity checks remain in force.
- Shield guidance warns to pre-charge when a killer is close to a downed body. A real matching pickup can be associated with a unique nearby body before a carry weld, using loaded animation timing.
- The pickup warning compares actual animation time left with the remaining original three-second rush reference and estimated approach. It explicitly warns when pickup may finish first. Carry/drop transitions are recorded without calling them a confirmed personal save.

## Completed-match findings

The reviewed session ran rc.44, before rc.45 was activated. Recorder integrity passed: 3,342 match events with zero dropped events and zero storage failures.

One recorded pallet request traded damage: damage arrived about 50 ms after request, the dropped state was observed at 71 ms, and killer stun at 154 ms. Earlier recorded occupancy was rejected while confidence alternated to 0.1. A separate armed hit was withheld by the reversal guard at about 5.23 studs.

Current-character player Highlight objects remained healthy during ordinary play. Native highlights appeared on the same characters repeatedly. This supports adding an independent conflict fallback; it does not establish which screen pixels disappeared.

Five shield rushes were accepted. Two received native killerstun stop receipts after three seconds, two stopped on walls, and one ended charged. One stun correlated with release of a tracked carried survivor; a wall stop also correlated with release. The latter demonstrates why a release alone cannot establish a successful save. No shorter-than-three-second server stun was demonstrated.

## Validation and limits

The complete official-Luau release gate includes existing regression suites, full-bundle lifecycle coverage, checksum/immutable-release validation, and 20 new scenario groups. The new behavior tests fail on the exact rc.45 baseline and pass on this source.

Fixtures do not prove live pixels, damage prevention, or a guaranteed save against an immediate survivor drop. An alert at pickup start cannot remove the native stun preparation interval. The guide provides earlier setup information and explicitly labels estimates.

rc.45 and rc.44 artifacts are retained unchanged. Skill checks, awake-only zombies, Shift-up slow vault, shield-relative controls, manual turning, and the flashlight's exclusion of rear blinds remain covered by regression checks.
