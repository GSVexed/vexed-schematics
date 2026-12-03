# Violence District Hub 2.0.0-rc.33 — Riot Shield timing, native scans and truthful charge HUD

## Scope
Only the three requested priorities: local 1.5-second stun-readiness experiment, local four-second charged-burst experiment, and a truthful visual readiness/burst indicator. Native manual steering, Q homing, collision recovery, other-game loaders and all settings remain unchanged from rc.32.

## Stun readiness
- Trigger native config patch without the previous 650ms wait when the original outgoing Rush is observed.
- Cache precisely identified RiotShieldClient closures, matched to the active character and sequence, to prioritise guard/cue patching. Prioritised bounded scan slices target the early timing window and never inject or alter a gameplay remote.
- If the real RushVelocity constraint appears after the first scan, retry the exact native renderer once for that accepted rush. Require a readback from the exact native upvalue before counting the patch.
- Time and categorize successful native `killerstun` server receipts independently of local patches. An early candidate is eligible only when its native readiness patch was in place before the configured target; two separate early receipts must exist before altering the game's native readiness gradient. Receipt timing is client-observed and does not prove the server has a 1.5-second stun rule.
- No unconditional instantaneous "ready" HUD. If the game never accepts an early stun, the native UI is not falsely accelerated.

## Charged burst
- Separate readiness, normal ramp (3s local request versus 4s native), and charged burst (4s local request versus 3s native) to avoid changing the wrong constant.
- Native Charge-to-RushStop receipt is recorded with whether the exact native burst upvalue was patched **before** Charge. A longer client-observed charged phase without prior readback does not count as an extended-burst candidate.
- Extended duration candidates remain unverified; prior observed 3.147s after Charge establishes that the old version did not obtain an authoritative 4-second burst on that attempt. No synthetic Charge, RushStop, hit or stun actions.

## In-match charge indicator
- New restrained two-track shield indicator appears only during an active, accepted rush and only while at least one timing experiment is enabled, with the menu closed.
- Upper track: native **3.0s reference**. Lower track: **local requested 1.5s readiness** (or **4.0s charged burst** when charging). Progress reflects elapsed client-observed time, not stun success.
- Distinct "PATCHED LOCALLY" or "PATCH PENDING" readiness state. Both tracks disappear immediately on server stop and never imply ongoing native motion.

## What is and isn't proven
Pinned Luau compiler, native closure/unit tests, full-hub lifecycle and compact UI fixtures exercise scanning, proper native identity, rush ownership, stop cleanup, timing evidence and honest progress. They cannot reproduce a real Roblox match or change server-authoritative stun and burst rules. Both timing experiments remain OFF by default in rc.33, with the earlier saved settings preserved. Set them under Shield -> Advanced Stun / Burst Settings to test, then compare the actual killerstun and matched charged-stop receipts. More live match evidence is required before claiming that the 1.5s and 4s goals succeed.

Installation is a checksum-verified fresh-join-only Violence District Potassium loader. The published rc.32 hub/loader are immutable rollback artifacts.

## In-match usage
Open the hub with Right Shift, go to **Shield > Advanced Stun / Burst Settings**, then explicitly enable either of the two experimental timing toggles. Return to Shield Pursuit or close the hub before using the item. During an accepted rush, the small timing panel shows the unchanged game three-second reference above the selected local target; charged rushes switch the lower reference to the requested four-second burst. This is an observation aid and never automatically activates Q, stuns a killer or lengthens the server's rush. Disabling both experimental toggles reverts the original native timing table and hides this new indicator. The rc.32 hold-Q steering and collision protection are unchanged.
