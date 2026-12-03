# Violence District — Full Project Reliability and Improvement Audit
**Audit date:** 3 December 2026  
**Baseline:** v2.0.0-rc.36 (published immutable release 68f66e9c39338aaf0ab5da9be1cc3cdc84b21f49)  
**Candidate:** rc.37 reliability pass, derived without changing other Roblox universes

## Scope and confidence

Reviewed the source architecture and integration/regression surfaces of the full 22-module hub: configuration, startup/bootstrap, UI and cursor/camera, visual ESP and zombie filtering, gun/flashlight/skill checks, auto pallet, auto parry, auto crouch, vault/no-fall/haste, shield guide/homing/motion/steer, input ownership, metrics, recorder/evidence, scopes, and runtime lifecycle. The existing compiled rc.36 payload contains 441,499 bytes. This is a source-and-fixture review, **not an assertion that every live server mechanic has been verified**.

Evidence: privately retrieved latest four existing rc.34 sessions (run 47047221012). One confirmed held-LMB incident involved an ~3-stud killer, a feint-reversal veto, 80 observed damage, and no pallet action request. A separate pallet action was server-observed as dropped ~73 ms after request, followed by a stun observation ~163 ms after request. Session drops and collector errors were 0. Those logs do **not** constitute a live rc.36 or rc.37 trial.

## Highest-impact source findings and candidate changes

| Priority | Subsystem | Source finding | Candidate change | Verification criterion |
|---|---|---|---|---|
| P0 | Auto pallet / camera | `pallet.available` rejected **any physical RMB held**, even when used only to orbit the camera. Native Aiming, TofAimZoom, flashlight active, override-look, item/action and focus restrictions already exist separately. This is a possible unlogged reason for no-drop incidents. | Remove the unconditional RMB veto; retain all native item and action guards. | Held LMB+camera RMB may request a native drop; item override look and Aiming still block. |
| P1 | Teammate ESP | rc.36 heals late/temporarily missing Player.Character, but the recorder only counted total highlights and did not distinguish a particular survivor's lost category, range, character or anchor. | Emit bounded lifecycle and per-player *state-change* records, with anonymized Instance values and explicit reasons. | Turning survivor outlines OFF/ON produces a pair of events, while stable frames do not spam. |
| P1 | Auto parry action arbitration | `Parry.finish` cleared `hub.actionOwner` when its **kind** was 'parry' even if another newer attempt owned it. Pallet already uses exact owner identity. | Give each parry attempt a distinct lease and clear only that exact lease. | Finishing an older attempt cannot revoke a newer action of the same kind. |
| P2 | Flashlight lobby setup | `hub.canEnable` refused flashlight configuration when network support had not yet mounted; the lobby deliberately leaves gameplay hooks dormant. | Allow *preconfiguration* in lobby, preserve native capability check when a round begins. | Lobby can enable preference without installing gameplay hooks early. |
| P2 | UI feature status | Overview counts configured boolean switches, not proven native/server effects. The current caption says 'Assist features enabled'. | Distinguish configuration from real observed support in a future UI pass. | UI never equates an enabled toggle to a confirmed in-game effect. |

The candidate changes should preserve the immutable SHA-256 bootstrap, no-cross-game installation, saved settings, and all existing native movement/action locks.

## Subsystem scorecard

### Combat assists: gun, flashlight and skill checks
- **Good:** Twist of Fate uses native-sized blockcast hulls, geometry/occlusion checks, shot identity windows, and separate native feedback; flashlight aims using the game's existing facing action and target range.
- **Risk:** `tofHitAt` is item-level native feedback, not target-specific stun/carry-save proof. A fire visual or shot trail is not a guaranteed server hit. Some flashlight target cache intervals avoid re-testing the latest occlusion for ~25 ms.
- **Improvement path:** Compare intended body part, actual bullet path, native feedback, and post-shot killer/carry state for each attempt. Do not silently reclassify visual hits as server saves. Avoid blind aim-strength increases that would generate more ghost hits.
- **Skill checks:** Native-result tracking and deliberate challenge matching exist. Regression coverage is strong, but per-match perfect-rate should be reported from the relevant submitted result type rather than assumed.

### Auto pallet
- **Good:** Official native drop method, side refresh, predicted crossing, obstruction and floor checks, anti-feint gating, owned action, bounded server-refusal retry, cooldown and post-action observation.
- **Risk:** rc.36 added last-chance defensive drops from close threats; these are intended to block an attack, **not** guarantee a pallet stun. A killer may still hit through a completed drop, or the server may reject the action for range/timing. The right-mouse camera veto was a separate input problem.
- **Improvement path:** Keep three outcomes separate: no request, accepted drop but no stun, accepted stun with damage. Measure client decision delay, native acceptance, drop animation and damage/stun order. Test RMB camera use with held LMB, actual item aim states, and killer reversals.

### Auto parry and Abysswalker crouch
- **Good:** Parry only reacts to supported observed attack animations with native distance, facing, occlusion and cooldown requirements; crouch is limited to the confirmed Abysswalker attack ID and shared Left Ctrl ownership.
- **Risk:** Until native parry cooldown/control confirmation is available, fallback input can enter an unknown cooldown state (deliberately fail-closed). An exact action ownership identity was missing. Forced crouch in multiplayer should not persist through legitimate menus/physical manual input.
- **Improvement path:** Maintain exact per-attempt lease; report 'native controller unavailable / cooldown unknown' explicitly; investigate a bounded, server-respected recovery only after obtaining reliable receipts.

### Riot Shield: steering, Q pursuit, body save guide and timing
- **Good:** rc.34-rc.36 improved native heading/velocity consistency, copied manual WASD before the controller clears it, bounded ownership/stop handling, line-of-sight correction and actual native rush/collision checks. Body/save guide uses current carried state and straight-line feasibility estimates instead of a universal magic distance.
- **Major constraint:** Four-second local charged phase has repeatedly been followed by native server stops around 3.07 seconds after full charge. No confirmed earlier server stun at 1.5 s exists in the analyzed sessions. Local HUD calculations do not change server authority.
- **Improvement path:** Prefer matched server feedback and correctly labelled local experiments over stronger client patches. Keep burst/charge experiments OFF by default until verified. Capture paired pre/post native timers and target collision/stun transitions on a fresh run.

### Visual ESP: players, zombies, maps
- **Good:** Hollow outlines, colour/mode configuration, player precedence over zombie classification, dormant zombie exclusion, generator-completed hiding and native window edge geometry.
- **Risk:** Engine Highlight instance existence is not proof that it drew a pixel. Role replication, character replacement, missing anchor, out-of-range state, per-frame visual budgets and engine rendering limits can all look like disappearing ESP.
- **Improvement path:** Bounded per-player visibility-state events from source, then inspect live evidence. Measure redraw churn and highlight budget during a full map with many hooks/traps/windows. Do not loosen the awakened-zombie filter to include dormant statues.

### Movement / fall / vault
- **Good:** Haste is a modest 2% multiplier on a native boost method and excludes accepted shield rush, native pallet/vault action and other owner locks. Fast vault respects Shift and a native eligible snapshot. Post-shield speed recovery checks native locks before acting.
- **Risk:** `noFall` suppresses some client fall reporting and rewrites native movement fields to fixed captured reference values (17/10/6). Different perks or legitimate modifiers could require different values; server-side acceptance remains unproven.
- **Improvement path:** Compare current native base speed, fall state, perk modifiers, hit/recovery state and actual position delta before changing constants. Make recovery idempotent and bound it to an observed fall-only state.

### UI, settings, camera and input
- **Good:** Seven-page responsive UI tests; explicit OFF/Aura/Aura+Tag modes; saved geometry; typed numeric sliders; Right Shift menu key with Left Ctrl reservation; cursor restoration; preserved aim FOV; checksum-verified per-universe bootstrap; staged setting writes with backup.
- **Risk:** A configured toggle is not the same as observed in-game readiness. Drag/resize can trigger multiple config/UI sanitizations per pointer movement; visual refinements should be assessed with actual rendered screenshots rather than assuming code-level geometry tests demonstrate polish.
- **Improvement path:** Distinct statuses ('OFF', 'ON—waiting for native support', 'ACTIVE observed', 'EXPERIMENTAL—local only') with minimal visible noise; coalesce resize/drag saves.

### Diagnostics, performance and lifecycle
- **Good:** Bounded recorder queue/session retention, private redaction of configured secret field names, no per-frame disk writing, sampled performance with frames and guarded modules, lifecycle scopes/cleanup, event-based rollback and isolated current universe.
- **Risk:** `shieldmotion` still obtains full synchronous `getgc` snapshots when a controller or settings change; subsequent introspection is sliced, but the initial snapshot may hitch. This is a *risk*, not a proven cause of observed frame gaps.
- **Improvement path:** Measure snapshot duration/cadence and cross-correlate with `performance.frame-gap`, rendering peaks, remote bursts, and native vault/pallet animations. Do not lower scan coverage blindly before measuring.

### Adaptive Q chase evasion
- **Not present in current rc.36 hub.** The earlier experimental auto-evade module was deliberately removed, while Q currently belongs to accepted Riot Shield pursuit.
- **Improvement path:** Separate keybinding/state machine and natural camera/movement constraints before bringing any juke/360 feature back. Do not let chase evasion trigger during native shield Q, vault, parry, chat, or menu. Make any new system observe and react to the player's movement without repeatedly selecting the same pattern or falsely claiming to predict private killer intent.

## Release acceptance

No new build is accepted just because a source diff looks sensible. It must:
1. Pass the pinned official Luau compiler and relevant native-engine fixtures.
2. Pass full-hub lifecycle integration and prior shield/pallet regression suites.
3. Preserve previously published immutable rc.36 assets and existing other-game autoexecs.
4. Publish a new checksum-pinned version and keep rc.36 rollback.
5. Be called **code-level verified** until a fresh live match confirms missed drops, teammate-visibility gaps, hit receipts and server-side shield limits.

**Post-test follow-up priority:** first validate an LMB+RMB chase/pallet encounter and teammate-outline continuity; next run Riot Shield pickup/save and post-stop speed observations; then review aim ghost receipts; then use measured performance data for targeted optimisation.
