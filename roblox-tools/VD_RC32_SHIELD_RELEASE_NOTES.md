# Violence District Hub 2.0.0-rc.32 — hold-Q killer pursuit during real shield rushes

## What Q does
- **Hold Q while an actual Riot Shield rush is running**. The feature waits for the native server-accepted RushResult and the character's owned RushVelocity constraint. It cannot start a charge, move outside that rush, fire attack remotes, teleport, change hitboxes, or create a stun receipt.
- The real opponent **killer** is eligible regardless of whether they carry someone. The existing RankedRole / Team identity filter rejects teammates, civilians and zombie NPCs. When carrying, the UI displays **[CARRYING]**, but the lock is not conditional on that state.
- It tracks a short, bounded extrapolation of observed killer movement. Reverse-direction jukes shorten prediction immediately; near-range steering turns faster (up to 240 degrees/second) without instantaneous 180-degree teleports.
- The target has a configurable line-of-sight/range check. If the killer goes behind a wall, homing yields **immediately to native manual steering**; it does not ram through walls or pretend to pathfind. Hold Q again or turn around a corner to reacquire.
- Releasing Q, opening the menu, losing window focus, death or a native RushStop revokes the homing direction. The feature never intercepts camera, mouse cursor or native WASD, and Q outside a rush does not steer.
- The current +4% standard / +3% charged forward assistance, sharp corridor turning and matched-stop native-velocity cleanup are preserved from rc.31, with no pre-impact wall cancellation.
- Shield page includes an opt-out toggle, adjustable 40-300 stud target range, 80-240 degrees/sec turn rate and live lock / carrying / occlusion status. Settings remain at schema 6; all prior preferences and compact UI are preserved.

## Evidence and limitations
Official Luau and deterministic fixtures test native acceptance, target eligibility when not carrying, tracking while carrying, rapid jukes, line-of-sight yield, physical key release, menu/focus release, and zero post-stop writes. These fixtures **do not prove a server stun or a successful live carry save**. The earlier experimental 1.5-second readiness and four-second burst still lack server validation and remain separate, disabled by default.

Installation targets only the checksum-verified Violence District Potassium loader on fresh joins; rc.31 remains a verified rollback, and other game loaders are unchanged.

## In-match feedback and compact layout
A minimal noninteractive Q target indicator appears only while Q is held in a real, accepted native shield rush, and disappears when Q is released or the rush ends. It distinguishes ordinary killer lock from a carried survivor and reports blocked line of sight. The regular Shield page fits the expanded compact hub window without scrolling; separate advanced timing controls remain available one click away.
