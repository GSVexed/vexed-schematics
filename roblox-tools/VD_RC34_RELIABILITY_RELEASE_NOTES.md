# Violence District Hub 2.0.0-rc.34

Riot Shield steering and auto-pallet reliability update, based on the verified rc.33 match capture from 3 December 2026. This release retains the existing hold-Q pursuit, manual shield steering, hold-LMB auto-pallet arming, settings and compact hub UI.

## Riot Shield

- Steer the native rush controller's verified heading so its body facing, movement direction and collision checks follow the same course. The previous implementation corrected velocity while the native renderer kept a separate heading and could overwrite the turn.
- Capture manual movement intent immediately before the native rush consumes it. A held WASD turn no longer falls back toward the camera because the native renderer cleared `MoveDirection` before the hub's update.
- Bind steering to the exact accepted attempt, character, root and newly created native velocity constraint. A pre-existing or replacement constraint cannot become the owned rush by name alone. Pauses, authoritative stops and expired ownership stop corrections.
- Discover the native controller and its cleanup closure even when the optional timing experiments are disabled.
- Revalidate a Q target's life, range, floor separation and line of sight on every correction. Check the predicted lead path before aiming ahead of a moving target.
- Measure consecutive post-stop slowness and exclude native pallet/vault actions from shield freeze reports. This does not force WalkSpeed or AutoRotate restoration.

## Auto pallet

- Add a bounded earlier commitment path for a close, sustained fast approach when no attack cue is visible. Keep distant, non-attacking projections more conservative.
- Measure position changes over a real sampling window, avoiding artificial stop/start signals from batched position replication. Retain reversal and stale-motion safeguards.
- Permit a narrowly qualified close attack after a genuine reversal has settled, rather than suppressing every drop for the full reversal window.
- Recover from a transient native action that did not start, without requiring LMB to be released. Server refusals require corrected geometry before a retry, and the retry budget is bounded per held press.
- Release the exact pallet action owner when the native action finishes. Keep outcome observation independent so it cannot unnecessarily block a subsequent shield/parry action or clear another action's owner.
- Preserve request identity through synchronous acknowledgement/rejection and errors after a native request was already created. Preserve the provenance of the one-stud proximity extension so rejected extended attempts remain disabled for that pallet.

## Evidence and limits

The latest rc.33 gameplay portion lasted 10 minutes 48.9 seconds within a 14 minute 15.3 second recording. The captured session snapshot contained 2,837 events, with no dropped events, recorder failures or hub errors.

All nine shield requests were accepted: five ended in native killer stuns, two in wall stops and two at the charged time limit. Both timed charged stops arrived about 3.07 seconds after native charge despite a locally verified four-second timer. The saved early-readiness setting in this match was two seconds; this was not a 1.5-second live trial. No Q-held turn was logged in this match, so Q changes require a new live gameplay check.

The first automatic pallet request dropped in about 100 ms. Damage was observed about 149 ms after the request and the stun was observed about 175 ms after it. A second automatic drop had no observed stun. These observations motivate the different treatment of close commitment and distant speculation; they do not prove that every future attack can be prevented.

The two `poststop-slow` reports coincided with a later native pallet drop and vault. Both recovered normally. No continuous shield freeze was demonstrated in this capture, so the fix corrects attribution rather than inventing a movement-property restoration.

The 1.5-second stun threshold and four-second charged burst remain client timing experiments, disabled by default for new settings. Explicit saved choices are preserved. This release does not claim server acceptance of those timing requests, guaranteed stuns, or zero ghost hits.

## Validation and installation

The release gate compiles every source module and the generated artifacts with the pinned official Luau compiler; runs core, shield, combat, guide, lifecycle, UI, complete-bundle and new feature regressions; checks reproducible bundle/loader bytes; and verifies the previous releases and unrelated repository paths remain intact. The new regressions also run against rc.33 to demonstrate that they expose the old failures.

New feature results: 30 shield scenarios / 84 assertions and 21 pallet scenarios / 76 assertions pass. The same cases fail 27 shield scenarios and 18 pallet scenarios on rc.33. These are behavioral regression scenarios, not 45 independently observed live bugs. Existing coverage also passes: core 55 checks, shield 106, combat 80, shield guide 83, lifecycle 16, UI/visuals 22 tests, archive parser 12 checks and complete-bundle integration 368 assertions.

The bootstrap pins the payload to an immutable commit and verifies its SHA-256 before execution. Installation updates the existing Violence District-only autoexec for future joins, verifies the previous installed release and retains a verified rollback. Native installer self-tests cover atomic replacement, failure rollback, integrity, ownership and other-file isolation.

Fixture checks establish the tested client behavior. They do not replace live Roblox gameplay or establish a server-side timing change.
