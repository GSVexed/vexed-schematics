# Violence District Hub 2.0.0-rc.31 — Corridor-safe full assistance and timing evidence

This release directly addresses the owner's clarification: **never reduce Riot Shield forward speed or manual turning just because a wall or corridor is nearby.** The wall-ahead shutdown and mid-rush collision-hold are removed.

- The +4% normal-rush and +3% charged-rush **forward correction remains available until the matched native RushStop**. Pre-impact wall probing, raycasts and automatic movement-yield are absent.
- Player-requested turns remain enabled for severe 90-180 degree input as well as ordinary corners. Turn rate is bounded (20/24 degrees/sec typical, 32/36 degrees/sec for a big requested direction change), never teleports, never steers the camera, and never activates without player direction.
- Physical stalls are observed for diagnostics but do not suppress forward correction or turning while the server still reports an active rush.
- The existing exact-attempt post-stop native RushVelocity cleanup and conservative movement-speed recovery remain. Only the **matched server stop** revokes extra movement writes.
- Optional 1.5-second client readiness and four-second charged burst remain priority research features, **not demonstrated server-authoritative overrides**. The client closure scan is now scheduled immediately on native Rush request and acceptance; timing receipts separately record when exact native gates were successfully patched relative to server response.
- The native readiness billboard is not proof of a stun. A genuine server killerstun and a carried survivor release remain distinct event types; previous match records still observed a charged stop around 3.147 seconds, below the requested four-second interval.
- Previous rc.30 compact UI, the removal of hold-Q, other assistance features, and all user settings are retained unchanged.

Tests include forward correction next to walls and during a physical stall, emergency turns in corridors, zero post-stop writes, matched stale-velocity cleanup, timing-closure readback and patch latency, native input and status preservation, and full integration. These are **offline tests**. No live Riot Shield early stun or four-second burst is claimed.

Rollback: immutable and checksum-verified rc.30. Installation may replace only `VexedViolenceDistrictHub.lua` in the Violence District scope; it must not affect other games or a currently running Roblox client.
