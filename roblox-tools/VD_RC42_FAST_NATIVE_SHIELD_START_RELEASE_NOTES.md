# Violence District Hub 2.0.0-rc.42 — Faster Shield Wind-up, Earlier Manual Boost, Original 3-second Stun Indicator

## The intended experience
When the killer picks up a survivor, activate the Riot Shield and close the gap quickly. The initial normal-speed acceleration should complete sooner, and you should be able to manually activate the extra Charge boost once the new ramp ends. Crucially, **the game's real stun-ready indicator always remains at the stock 3.0-second reference**. Local boost input readiness is not stun eligibility. No claimed server-side bypass.

## Evidence used
The completed rc.40 match included nine accepted shield rushes and two genuine killer stuns at about 6.08s and 13.19s since native rush start. Physical speed during the old local 3s startup ramp followed that profile closely: approximately 10 at 0.1s, 14.1 at 1.9s, and 17 studs/s beyond 3s. The hub's requested extra +7% normal velocity correction was **not** reflected in those physical speeds, suggesting that the exact native ramp is a stronger route to improved early travel. Four-second local charged phases were stopped by native receipts around 3.06–3.08 seconds after the additional Charge, so the extra second remains unverified.

The separate **2% haste** feature patches the animation controller's `_getSpeedBoost`, but intentionally excludes active shield rushes (native `RushVelocity` and accepted shield attempts). It cannot validate shield speed or be assumed to stack.

## rc.42 changes

- **Fast-start wind-up enabled by default**. Shortens the native `RiotShieldHitbox.RAMP_TIME`, exact factory-captured startup ramp, and live native velocity renderer from 4s stock (3s rc.41) to configurable **2.0 seconds by default** (1.5–4s slider). Normal native speed still starts at 10 and smoothly reaches 17 studs/s. The original rush and stop remotes, hitboxes, collisions and native heading remain unchanged.
- **Subtle native startup animation acceleration.** Where the exact linked original `RiotShieldClient` factory exposes active startup/transition `AnimationTrack` objects, speed their playback by **12% (1.12x)**. The hub records exact readbacks, restores original speeds after native stop/unload/round end/character change, and does not change another writer's track speed. If unavailable, it fails closed rather than accelerating unrelated animations. The track playback speed may be cosmetic; it is not an automatic native/server phase transition or guaranteed live outcome.
- **Manual boost available at ramp completion (local gate; enabled by default).** The *separate* native Charge input guard is targeted to the end of the fast ramp (normally 2s). Q steering and carrying-survivor save guide share the correct native start clock and exact ramp target. This does **not** fire Charge automatically, forge a server message, or assert that a server accepts a boost before 3s.
- **Actual native stun-ready indicator locked at 3s.** The source `STUN_READY_TIME` table, original native indicator UIGradient duration, factory readiness capture, native startup ready callback, resume-ready animation callback and FOV ready cue remain unchanged at **3.0 seconds**. A separate 2s manual Charge input must never produce a misleading early stun-ready animation. Original indicator wrapper is observation-only and records a readback of three seconds; missing/foreign callbacks are unverified rather than called synchronized.
- **Config and GUI.** Advanced Shield settings now have fast-start toggle/ramp slider, boost-after-ramp toggle, experimental 4s charged-duration toggle, optional *custom* early boost input toggle/slider (only used when ramp-linked boost is disabled), and an explicit STOCK STUN CUE 3s warning. Saved rc.41 settings and other hub functionality remain intact.
- **Per-attempt diagnostics.** `shield.ramp-speed-sample` (at most 16 short-interval actual physical speed samples during the first 3.75s), `shield.ramp-target-reached`, `shield.early-boost-physical` (at most 5 observations in the first second after manual Charge), exact original stun indicator age/readbacks, original startup/transition track edit/restore receipts, matched incoming server RushStop reason, and existing carry-release/early-contact evidence. No additional game remotes, decompile or per-frame recording.

### Theoretical straight-line distance during the first three seconds

| Normal 10→17 studs/s ramp | Straight-line travel at t=3 |
|---|---|
| Original 4.0s | 37.875 studs |
| Prior 3.0s local ramp | 40.5 studs |
| **New 2.0s target** | **44 studs** |
| Optional 1.5s target | 45.75 studs |

That +3.5 studs versus rc.41 is the result of integrating a *native* ideal speed ramp, **not** a confirmed server-recognized travel gain. Collision, player steering, network reconciliation, killer pickup duration and target movement affect the real save window.

## Post-match verification
After a **fresh rc.42 join**, go to Shield > Advanced. Enable Fast-start wind-up (2.0s) and Boost as soon as ramp finishes. The native stun indicator should still finish at **3.0s**. During a normal pickup save, start rush, observe whether normal speed reaches 17 studs/s around 2s, then manually trigger the extra boost as it becomes locally available, before trying for a true stun after 3s. After the match, retrieve owned private recorder sessions to correlate the real physical acceleration, native stun cue, outgoing Charge, server stop/carry release and possible rollback. An early local charged animation is NOT proof of a server-accepted boost.

## Release gate
Official pinned Luau compiler, six or more native ramp/boost/animation tests, stock indicator invariant tests, native timing and stop ownership, auto-pallet high-ping, Q steering and guide, saved settings, complete generated hub integration, immutable SHA256-pinned loader, and exact rc.41 rollback. Published release does not restart active Roblox or alter other universes.
