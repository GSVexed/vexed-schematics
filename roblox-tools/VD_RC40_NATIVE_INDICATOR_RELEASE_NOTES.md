# Violence District Hub v2.0.0-rc.40 — Original Riot Shield Readiness Indicator Sync and Comprehensive Diagnostics

## Requested behaviour

When **Early charge readiness** is ON and a time such as **1.5s, 2.2s or 2.7s** is selected in Shield > Advanced, the **game's original stun-ready UI animation** should use that same *local* readiness duration—not merely a duplicate HUD bar. The change must not claim the killer can actually be stunned early unless a matched server receipt confirms the outcome.

## Implementation

The captured native RiotShieldClient contains an exact UIGradient/TweenInfo indicator function, separate from the native Charge input gate and factory-captured animation timers. rc.39 could patch the captured indicator duration, but when discovery happened after the native function launched its original tween, an existing three-second animation could not retroactively speed up.

rc.40 prepares the **exact native indicator callback in its verified linked factory**. At the moment the factory launches the game's **original** indicator function, the wrapper sets and reads back the native function's captured duration from the current request (1.0–3.0 seconds, selected in 0.1s increments). It then calls the game's original callback normally. This does **not** create another UI, fake gradient fill, send a remote, change cooldown, rotate the player, or modify the native attack hitbox.

The callback is strictly owned by the linked native RiotShieldClient factory, only installed when the current character and exact upvalue layout match, restored if early charge is disabled or the character changes, and restored on hub unload. If the native client changes or the original indicator was created before discovery, rc.40 does not patch an arbitrary unrelated UI: diagnostics explicitly report that the cue could not be proven synced.

**Client UI vs server truth:** this synchronises the native *local* indicator timing when a supported native callback is identified. Roblox's authoritative server still controls stun eligibility; local green/ready UI does not establish that a 1.5-second contact will stun or force a carry drop. The previous four-second charged-phase local timer likewise remains unverified by server stop receipts.

## Diagnostic collection shipped automatically

Uses the existing owner-local four-session VD recorder, without additional gameplay injection, external upload, decompile, per-frame polling or sending data while in a match. The existing private post-match retrieval flow can be used after a completed session, if approved for that session.

New bounded events:
- `shield.native-indicator-factory-prepared`: exact native indicator linkage and prewarm success.
- `shield.native-indicator-launched`: actual native callback invocation, selected target, duration readback and whether it matched before tween creation.
- `shield.native-indicator-visual-sample`: maximum **22 samples per accepted, early-enabled rush**, spaced at least 160 ms, only in the first 4.15s. Captures actual native clock and gate readback, cue duration, and, where the native function exposes its own UIGradient object, its raw XY offset and Enabled/Visible flags. Does not search unrelated PlayerGui elements or fabricate an observed pixel.
- `shield.native-indicator-selected-boundary`: one bounded marker at the configured local target (when the selected boundary was observed).
- `shield.early-native-charge`: existing outgoing native Charge observation expanded with local indicator launch duration/match and native visual sample count.
- `shield.native-indicator-outcome`: one correlated terminal event with native cue match, UI sample count, real local Charge attempt, native timing gate and exact matched server stop, stun-receipt classification and stop origin.

Existing events retained without expanding scope: native timer updates, exact capture readbacks, independent native movement/charge phase, wall-contact observations and post-wall recovery, survivor carry release classification, native `RushResult`/`RushStop` signals, Q pursuit speed/stop evidence, auto-pallet high-ping decision/latency/stun/damage, performance frame gaps and ESP player visibility transitions.

Recording remains local, rate bounded, no constant screen capture, usernames or credential collection; recorder applies redaction, capped queue, session retention and private post-match collection. A missing native gradient object is explicitly labelled **not observed**, rather than silently calling the on-screen indicator verified.

## Verification and release safety

Regression tests include:
- First native indicator launches with 1.5-second captured duration.
- A different selected slider value (2.2s) launches the original cue at the correct time.
- No early cue, remote injection or invented server stun.
- Bounded sampling with no fake claims when actual UIGradient is unavailable.
- Unknown/foreign factory remains untouched.
- Unload restores exact original callback and native duration.
- Independent strict-server model still rejects premature contact with a locally synced UI.

All original shield timing fixtures, Q handoff, +7% normal and +5% charged local speed requests, latency-aware native pallet handling, visuals/aim, full-hub integration, checksum-pinned loader and rollback checks must pass before release. Changes remain opt-in: the early-readiness and four-second charged-phase toggles stay configured by the user's saved settings. The user's current rc.39 will be preserved as rollback, and no running Roblox process will be restarted.

## Next gameplay check

On a **fresh rc.40 join**, set Shield > Advanced > Early charge readiness ON, choose **1.5s**, and use the Riot Shield normally. Observe whether the original in-game indicator finishes at the chosen time, then independently check whether hitting the killer at that time causes a genuine stun/carry release. After the match, inspect exact cue-launch, visual observation and matched server outcome events. The local indicator can be correct even if the authoritative stun is still three seconds.
