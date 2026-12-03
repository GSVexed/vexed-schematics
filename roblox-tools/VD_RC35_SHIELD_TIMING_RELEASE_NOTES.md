# Violence District Hub 2.0.0-rc.35 — Riot Shield timing

This release repairs the client timing paths behind early native Charge input and the requested four-second charged phase. It preserves rc.34 steering, hold-Q pursuit, wall handling, cleanup, auto-pallet behavior and saved settings.

The requested outcomes are a 1.5-second early stun and a four-second charged burst in a real match. Those live outcomes remain unverified. The implemented changes establish consistent local timing and better evidence of what actually ends a rush; they do not establish a changed server stun threshold or duration.

## What changed

- **Patch the timers used by future rushes.** The native controller copies duration values into a factory and then into each new renderer. Updating its configuration table or one existing renderer does not update all of those copies. The known native factory now receives the requested ramp, readiness and charged-phase values, and each active renderer is checked separately.
- **Keep readiness cues consistent with the input gate.** The native Charge gate, indicator, initial animation readiness, resumed animation readiness and readiness FOV scheduling use their verified captured slots. Changing a number cannot reschedule a callback that has already been queued; preparation before a later native start and the next rush avoids claiming that retroactive effect.
- **Prepare already-loaded native initialization when available.** A narrowly identified native `start` function can be wrapped to apply configuration before it creates its timing captures. The wrapper calls the original function with unchanged arguments, return values and errors. Unsupported executor introspection or changed native signatures leave that optional preparation unavailable.
- **Check the current attempt at activation.** A native Charge observation rereads the actual renderer, duration, rush clock, charge clock and gate. The gate must agree with the current renderer's character, sequence and clocks. An old successful patch flag or a similarly shaped stale function is insufficient.
- **Observe local expiry before the original stop executes.** An owned renderer slot forwards the original native stop call unchanged while recording whether it was a local charged-duration expiry. An incoming stop without that observation is labelled as such; it is not automatically called proof of a separate server timer.
- **Measure movement beyond three seconds.** Bounded observations record the native charged clock, active state, actual attached constraint and physical horizontal speed during the three-to-four-second window. A cached constraint pointer and a delayed stop receipt no longer stand in for continued movement.
- **Keep the selected timing window separate from any sub-three-second stun.** Under-three-second receipts and receipts close to the selected target are counted separately. A 2.8-second receipt cannot count toward the selected 1.5-second window. A small receive-time allowance is explicitly recorded; even a matching receipt does not establish the exact server eligibility threshold.
- **Show charge readiness accurately.** The timing HUD prefers current native clock readbacks and labels fallback request age. It shows local application only when the observed gate matches the selected setting. The native indicator handles its own animation; the hub no longer competes with its gradient tween.
- **Observe native wall requests without changing them.** The existing outgoing observer records matched WallContact requests as another causal boundary. It does not issue, delay, repeat or alter a gameplay request.

The burst setting requests a **four-second charged phase including the native half-second acceleration**, rather than four full seconds after acceleration. The native target speed remains 22 studs/s. The existing optional three-second normal rush ramp remains a separate setting consequence.

## What the existing match actually establishes

The last verified capture ran rc.33 with a **two-second** early-readiness setting. It was not a 1.5-second test. All nine Rush requests were accepted; five ended in killer stuns, two in wall stops and two in charged stops.

The two full charged-stop intervals were **3.075249 seconds** and **3.073623 seconds**, measured from the client's outgoing Charge observer to its matching incoming stop callback. The captured renderer duration had previously read back as four seconds. These observations show that the previous request did not produce an observed four-second full burst in that match. They do not by themselves identify the first native stop path or prove an independent server cap.

All twenty logged timing events in that match were already-equal values: readiness/cue 2→2, ramp 3→3 and charged duration 4→4. The old implementation skipped a write when the value already matched. Those events therefore establish readback/tracking, not twenty freshly performed writes.

The earliest native Charge was about **3.807 seconds after Rush**; the earliest matched killerstun was about **4.828 seconds after Rush**. Neither tests early Charge at 1.5 seconds or an under-three-second stun. Native charge-clock, native local-stop entry and current module identity were absent from that capture.

The saved native client has Rush, Charge and WallContact outbound paths. Its native local stop emits a local BindableEvent. No separate native outgoing Stop remote was found in that saved implementation. The code therefore does not invent a Stop echo or refresh protocol to explain the observed duration.

## Native identity and limits

The slot map was checked against saved ranked and casual native modules from place version 11007; both copies had identical bytecode. RiotShieldClient SHA-256: `0d4d940be7de42564f4aa939fa02e7ba3b6e09800febf543efd3482bca4b4c11`. RiotShieldHitbox SHA-256: `93d3b3e9bb8ce5546c23ecc7b3e537ab664a56044d5ce55db5d5a9d7945bf99c`.

Current live bytecode identity is not established by this release. Runtime changes require the known configuration profile and matching function signatures, object references, ownership and timing identity. No private native module bodies are included in the public release.

The saved native Charge request carries character and sequence, without a desired duration or stun-ready time. Earlier local input acceptance does not establish earlier server collision stun eligibility. Incoming stops, native collision handling and original cleanup continue to execute. No repeated Charge, delayed Charge, native-clock rewrite, synthetic input or movement after a matched stop is introduced.

## Settings and use

The requested trial settings are **Early charge readiness enabled at 1.5 seconds** and **4-second charged burst enabled**, under Riot Shield → Advanced settings. The native second activation remains manual. Existing saved settings are preserved, including the two-second value in the previous capture; selecting 1.5 seconds is necessary to run that specific trial. Timing features remain disabled by default for a new configuration.

The first useful live check is a fresh join showing rc.35, followed by a native Charge activation near 1.5 seconds and an unobstructed charged phase. A valid timing result must identify the native clocks and applied values for that same attempt. For a long burst, evidence must include active physical motion after three seconds and the original stop path. A successful early killerstun needs a matched native outcome within its observed window, distinct from local indicator progress.

## Validation and delivery

The release gate checks deterministic bundle and pinned-loader bytes, compiles the complete source and generated artifacts with official Luau, runs the existing core/combat/shield/guide/lifecycle/UI/full-bundle and rc.34 reliability regressions, and runs new timing contracts against both this release and the exact rc.34 baseline.

The independent native-contract suite exercises by-value duration capture, future renderers, manual input boundaries, phase and clock identity, native stop behavior and a separate server-acceptance model. Its baseline comparisons expose actual behavioral differences rather than merely checking new status fields. The validation artifact contains the exact completed results.

The two new timing suites pass **28 scenarios and 196 assertions**: 13 native-contract cases with 97 assertions, plus 15 focused readback, observation and ownership cases with 99 assertions. On the exact rc.34 baseline, the same suites expose five and twelve named behavioral failures respectively. These are regression scenarios with overlapping concerns, not seventeen independently observed live bugs. Independent review additionally exercised five fault-injection cases with twenty assertions.

Existing coverage remains green: core 55 checks, archive parser 12, shield 106, combat 80, shield guide 83, lifecycle 16, UI/visuals 22 tests, complete-bundle integration 368 assertions, rc.34 shield reliability 30 scenarios/84 assertions and rc.34 pallet reliability 21 scenarios/76 assertions. The artifact identity gate also checks that the pinned commit actually contains the validated hub bytes and that the manifest names this release's exact files.

The immutable bootstrap verifies the payload SHA-256 before executing it. The established installer verifies the previous owned bootstrap and retains a verified rollback for future joins. It does not reload an ongoing game. Live acceptance remains explicitly false until current-client gameplay provides the corresponding evidence.
