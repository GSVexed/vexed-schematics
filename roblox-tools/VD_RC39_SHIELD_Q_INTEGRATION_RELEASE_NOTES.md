# Violence District Hub 2.0.0-rc.39 — Cohesive Riot Shield, Q Pursuit and High-Ping Pallets

## Why this release

This integrates the already-published rc.38 shield-speed and high-latency pallet pass with a separate review of **hold-Q Riot Shield pursuit**, ensuring the speed increase and Q guidance agree. The owner's current verified PC autoexec before this pass is rc.37; rc.38 was published but not yet verified installed. The installed file is updated only for **future joins**. Existing saved settings and unrelated Roblox universes are untouched.

## New Q cohesion fixes
- **One shared speed model.** Native 10-to-17 ramp, +7% normal ram and +5% charged boost now use `ShieldSteer.requestedSpeed` for both the actual (local, attempt-owned) velocity request and the velocity passed into Q's killer-lead predictor. No silent Q assumption that a 23.1-stud/s charged local request still travels at stock 22.
- **Smoother Q-release handoff to WASD.** When the user physically releases Q while controlling a real ongoing native rush and manually steers, a bounded additional turn allowance fades smoothly over 0.4 seconds, starting at no more than 110 degrees per second. No snap, artificial camera movement, CFrame teleport or new gameplay input; no handoff for menu/focus loss or disabled Q.
- **Hard stop ownership.** Q target, manual-handoff token and heading/velocity correction are revoked on exact matched native wall/charged/killerstun RushStop. A new rush never inherits the previous Q handoff.
- **Retained target safety.** Fresh same-floor alive-killer validation, 75ms bounded target searches, continuous wall line-of-sight checks, carrying preference, small lead on direction reversal, real native heading synchronisation, manual mouse-look and keyboard ownership are retained. Q never triggers a shield rush automatically.
- This Q feature is **shield pursuit**, not the earlier experimental adaptive chase-evade Q concept. The two are not combined on the same key.

## Changes inherited from published rc.38
- Normal ram local correction +4% -> **+7%**, cap 18.9 studs/s, yielding a requested 18.19 studs/s for native 17.
- Separately charged speed request +3% -> **+5%**, cap 23.4 studs/s, yielding requested 23.1 studs/s for native 22. These are **not verified server-approved physical speeds**.
- High-ping pallet samples local RTT at 400ms intervals. The previous 250ms cap is expanded up to 450ms plus up to 100ms of observed jitter (capped 550ms effective). When batched movement hides an approach, a **visible, committed native swing** can qualify for bounded pre-arm with same-floor reachable pallet, facing, plausible collision lane, valid interaction and prior motion history. High RTT cannot guarantee immunity to killer-side lag compensation.
- A matched server wall stop gets earlier cleanup of a **stale local controller** (0.18/0.50s wall-specific checks) and earlier guard-protected recovery from lingering unexplained crawling. These do not bypass actual server-authoritative wall self-stun, `IsStunned`, `Slowserver` or action locks. Up to seven passive post-wall observations are logged for the specific wall collision/pallet-drop-lock complaint.
- The previously requested four-second charged boost duration **still has no matched four-second live receipt**: the most recent previously-recorded rc.36 match had three server/native stops approximately 3.165, 3.181 and 3.183 seconds after Charge even with a locally verified four-second timer. The client does not fake movement after RushStop or falsely label an early stun server-accepted.

## Coverage and release acceptance
The native shield and Q regression suite covers charged/non-charged prediction, smooth manual handoff after Q, carrying/noncarrying killer lock, sharp direction reversals, line-of-sight revocation, no native heading fallback, real WASD/camera, matched wall/charged stop, stale cleanup, speed noncompounding, late item-state changes and no post-stop writes. Existing pallet, parry, visuals, full-bundle, official Luau compiler, release identity, checksum and rollback suites must pass. Deterministic fixtures are not live server proof.

The actual PC installer verifies its existing rc.37 loader and retains that exact version as a local rollback, while the release itself separately retains the published rc.38 immutable assets as an optional baseline. No currently running Roblox client is restarted or reloaded.

## Focused live verification
On a new rc.39 join, compare normal vs charged shield velocity while holding Q on a visible killer, then release Q and manually steer around a pallet. Observe whether the native wall collision applies its true short movement/pallet lock and compare new wall-recovery records. For high ping use held LMB near a genuinely reachable pallet and inspect native request, drop, stun and damage separately. Avoid promising four-second burst, early stun or reduced server wall-stun without receipts.
