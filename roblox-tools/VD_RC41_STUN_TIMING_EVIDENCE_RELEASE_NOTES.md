# Violence District Hub 2.0.0-rc.41 — Riot Shield Real Stun-Timing Evidence and Earliest-Arrival Guide

## What the latest rc.40 match actually established

Read-only retrieval of the four latest VD-only sessions, private workflow 47059963127. The completed ~17.8 minute match used **rc.40** with no recorder drops and nine native Riot Shield rushes.

- Initial six rushes used **1.5-second local readiness**; remaining three used **3.0 seconds**. Native guard readback matched the selected value. Five actual native indicator invocations in the match read back a correctly patched **1.5-second cue**. The post-rush indicator outcome nevertheless claimed each had not launched: the original callback was invoked **~1ms before the RushResult acknowledgement**, and rc.40 incorrectly required the acknowledgement before attaching the recorded callback to its exact attempt.
- One short attempt (attempt 2) sent native Charge around **2.24 seconds after the actual native rush start**. Bounded client hitbox geometry reported the killer within approximately 5.6 studs with a native killer-overlap flag; ~36ms later the **matched server stop was "wall" at approximately 2.27 seconds**. This is NOT a matched killerstun. It cannot establish whether the server interpreted a failed killer hit as a wall stop, collided with different geometry, or used another stop condition.
- The **two matched native "killerstun" receipts** occurred at **6.08s** (attempt 6) and **13.19s** (attempt 3) from their actual native rush starts. Native manual Charge activation was **3.71s** and **11.30s** from start respectively; so successful stun receipts occurred approximately **2.37s** and **1.89s** after the *separate* Charge request. In attempt 3 a nearby observed carried survivor was subsequently released (1 tracked, 1 released).
- No matched killerstun was observed before three seconds of native rush age. All other attempts stopped for charged duration or wall contact; no early carry drop without killerstun was demonstrated.
- Existing four-second *local* charged timer is still stopped by incoming receipts after approximately 3.06-3.08 seconds, with no verified 4-second live burst. Do not confuse local timer readback with server duration.

## Feasibility audit: Can the client make the server perceive three seconds faster?

The captured native client has mutable **STUN_READY_TIME** in both RiotShieldClient and RiotShieldHitbox, local indicator, animation readiness and native guard references. The rc.40 match verifies these client-side values can become 1.5 seconds while the actual killerstun evidence remains only beyond three seconds. The outgoing native Charge is associated with character and sequence, not a proven server-trusted client elapsed-time argument. There is no recovered unreplicated server Rush/Charge/WallContact listener and **no evidence of a client-controllable server stun clock**.

Changing `os.clock`, the GUI tween speed, native animation playback, a local guard or client Hitbox constant cannot be presumed to accelerate time on the Roblox server. Do not invent a time bypass, replay a remote, fake a RushStop, spoof server stun or claim success from a local visual. Roblox's own client/server boundary and clock documentation explain this separation.

## What rc.41 actually improves

1. **Pre-ack native indicator ownership.** Capture the exact original native indicator invocation on the currently requested native rush *before* `RushResult` arrives, with a bounded native request timestamp and sequence guard. Keep precise actual cue length and `beforeServerAck` status through acknowledgement, Charge and terminal event. Do not borrow old/stale attempts or create another fake indicator.
2. **Early contact classification.** Record a single bounded native `wall` terminal event when the client's own immediately observed geometry shows an early killer overlap, with rush age, Charge seen, contact distance and native wall geometry. This is an evidence marker—not a forged hit or altered remote.
3. **More complete receipts.** Terminal native-indicator event separately includes native rush age, local Charge age, Charge-to-stop duration, chosen local cue and whether the cue began before server acknowledgement.
4. **Earlier effective contact planning.** The existing shield carry-save guide prefers the real native rush start clock when available instead of only the later RushResult acknowledgement. It visibly distinguishes the configured early **local** cue from the **stock 3-second reference**, with an estimate of time remaining. It never claims a server-verified early stun or auto-sends Charge. This helps plan rushes already in progress to make contact around or after the ordinary minimum, instead of wasting shield at ~2.2 seconds.

## Higher-value hypotheses left for genuine live investigation

- **Initial rush time versus post-Charge boost time:** real stuns occurred under three seconds after the second Charge activation but well over three seconds after the initial rush. The server's precise threshold is not directly exposed; test earliest ordinary successful contact on the correct native rush clock, not the second-activation clock.
- **Early carried-survivor drop without a killerstun:** external item documentation says a shield hit can force a carried survivor to drop, but doesn't establish whether a sub-three-second hit without stun works. Existing passive post-contact and carry-release records distinguish these outcomes. Do not advertise this as working without a matched receipt.
- **Collision classification:** the under-three-second killer geometry overlap followed by a wall stop deserves investigation without assuming the server considered it a stun; precise native wall contact, target contact, carrying state and rush age are already recorded.
- **Server time acceleration:** no supported or verified client-side path identified, so no clock-spoof or invented server remotes were added.

## Testing and release safety

The pinned official Luau compiler, native indicator pre-RushResult race fixture, shield timing contracts, exact native speed/stop/ownership, guide, high-ping pallet, Q handoff, full-hub lifecycle and immutable checksum/rollback tests must pass before installation. All existing rc.40 features, settings, autoexec isolation and four-session private recorder remain intact; no current Roblox client is restarted. Use fresh join after rc.41 installation. Data is recorded locally and can be transferred read-only to a new **private** branch after the next completed match.

**Bottom line:** Better timing evidence and positioning assistance are real improvements; **an actual sub-three-second server stun is not established** by the current client modifications or live records.
