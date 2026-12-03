# Violence District — Full Research, Reliability and UX Overhaul
**Preparation document — 2026-12-03**
**Working base:** `v2.0.0-rc.26` from `vd-rc26-premium-ui-overhaul-20261203`.
**Status:** latest rc.26 match collected and verified; action-ready research handoff. Installed rc.26 remains untouched until the next release is validated.

## 0. Operating requirements

**The user's first rc.26 match is finished.** Its private diagnostics have already been retrieved and SHA-256 validated (details in Section 0A). Start from that evidence rather than triggering another read of the same match. Do not re-execute, reset the current game client, change Potassium autoexec, or alter any other game's loader without an explicit release reason. Read the existing verified diagnostic transfer and analysis results before making code changes.

The previous match included **a mid-match rc.23 -> rc.24 full-hub replacement**. Treat session boundaries as authoritative. For this new match, examine session start and shutdown reasons; only call a trace `rc.26` if its manifest confirms it. Match records may contain partial sessions or restarts; never merge timestamps from unrelated capture epochs. Preserve every raw capture independently for offline audit.

No claim of server-accepted outcomes based solely on client UI, local animation or a remote request being sent.

## 0A. Fresh rc.26 match — verified diagnostic results (3 December 2026, ~01:05 UTC)

**Evidence and access:** SHA256-verified private Windows-runner transfer branch `GSVexed/chatgpt-minecraft-testlab:vd-hub-diagnostics-47010394529`; retrieval [Actions run 47010394529](https://github.com/GSVexed/chatgpt-minecraft-testlab/actions/runs/47010394529). Parsed with the private audit scripts under branch `vd-rc26-postmatch-shield-audit-20261203`; full focused [Actions run 47010708858](https://github.com/GSVexed/chatgpt-minecraft-testlab/actions/runs/47010708858). All four verified sessions explicitly report **v2.0.0-rc.26**, build `20261203d`. The main match lasted **594.24 seconds, 1,607 events**, with **0 dropped records and 0 recorder failures**. Three other short/lobby/teleport sessions are separate; do not mix their timestamps. The installed hub/autoexec is still rc.26.

**Six real server-accepted Riot Shield rushes** in the long match; `RushResult` returned cooldown **50 seconds** for each. Reconstructed native server `RushStop` event outcomes (the old `shield.early-stop` parser labels `wall` as "unknown"; **do not repeat that parser error**):

| Local match-time Rush start | Server stop | Exact native reason | Age at stop | Notes |
| --- | --- | --- | --- | --- |
| 225.352 | 228.498 | `killerstun` | 3.146 s | Genuine server-registered stun |
| 296.381 | 297.966 | `wall` | 1.585 s | Actual physical speed **0.45 studs/s** on stop |
| 356.208 | 360.665 | `killerstun` | 4.457 s | Native `RushVelocity` remained/reappeared at **363.308** (2.643 s after server stop); extra 0.49s rush observation |
| 428.084 | 434.839 | `charged` | 6.755 s | Native `Charge` at 431.693; **3.147 s** to server stop despite **requested 4s** |
| 506.599 | 509.536 | `wall` | 2.937 s | Physical speed **19.16 studs/s** at server stop (possible collision/client desync) |
| 562.607 | 566.644 | `killerstun` | 4.037 s | Genuine server-registered stun |

**Totals:** 3 `killerstun` events, 2 genuine `wall` events, 1 `charged`. Both wall results were in the raw `shield.server-signal` remote arguments despite the old normaliser labelling them `unknown`. The server-stop guard was invoked **six times**, and the physical-stall guard **zero** times. All six server-stop-guard records reported a native movement constraint still present when stop arrived. `shield.rush-ended` and `shield.rush-observed` fired together during two cases, suggesting stale/rebound `RushVelocity` state after a stop and a possible reason the player felt the rush continue. This is a serious bug hypothesis **not yet proven causal** by sparse (~1.5s) physical-speed samples. It requires server-acknowledged cleanup/state tracking, not cosmetic speed tuning.

**The requested 4-second shield burst is NOT confirmed.** The module recorded one `shield.native-burst-constant` successfully patched 3→4 with local readback, but the only fully observed `Charge`→`RushStop("charged")` lasted **3.147 seconds**, including network delivery. A client-side constant write does not extend the server's authoritative timer. Diagnose whether an additional server-side limit applies and fail honestly if it cannot be changed by legitimate client inputs. Do not claim the 1.5-second early stun target is server-confirmed; the actual `killerstun` stops were at ~3.146, 4.457 and 4.037 seconds since request.

**Suspected shield ghost hit:** User reports visually hitting a killer without stun. There are no server `killerstun` receipts for two wall stops or the charged-only stop. The result might be a wall-hitbox collision near a killer, an insufficient charge, or a client/server visual mismatch, but the logs lack exact enemy geometry and impact hitbox, so **which of these was the reported ghost hit is unverified**. Add lightweight event-timed collision and target-eligibility observability if necessary; avoid guessing.

**Public game mechanic cross-check:** Riot Shield's documented behaviour is to stop on a wall or killer, use up to 35 seconds for the overall charge, require 3 seconds for a stun, and use a 50-second cooldown. The native current-match server receipts are higher authority than community descriptions.

**Next release's highest priority investigations (must happen before aesthetics/feature count):**

1. **Wall & server-stop lifecycle:** ensure exactly one owned shield-motion state per accepted rush, no lingering corrections/rebound `RushVelocity` after `RushStop("wall")` or `killerstun`; restore native handling, prevent control lock. Improve the stop reason parser to preserve `wall`.
2. **Ghost-hit diagnosis:** correlate precise killer-vs-wall hitbox collision, enemy state, distance and native `RushStop` message; distinguish normal push from stun and actual survivor release. Do not manufacture server acknowledgement.
3. **Four-second burst feasibility:** verify server-end time after native 3→4 patch; separate charged-phase animation, movement constraint, client closure and authoritative stop. Preserve user preference for **4s target**, but mark unavailable/unverified unless the server actually supports it.
4. **Pallet/other combat and UI:** review the entire system as laid out below; do not let shield work eclipse the rest of the hub. The main session included 1 pallet request, 1 confirmed drop and 1 observed stun; analyze timing for further improvements and false positives before modifying.
5. **Performance:** track any frame stutter or overwritten movement/input; no changes to the user's Windows drivers or other games.

**Deliverable:** a single tested, integrated next hub release with a clear working/experimental status matrix and a usable feature changelog, scoped immutable loader and a rollback. The project is **not complete** merely because code compiles.

---

## 1. What is actually in the current base

The present rc.26 hub is approximately 4,110 lines, with major modules:
`Config`, `Scope`, `Rules`, `Bootstrap`, `Recorder`, `Cursor`, `Camera`, `Visuals`, `Assist`, `Pallet`, `Evidence`, `Parry`, `ShieldSteer`, and a rebuilt `Ui`.

Important modules are separately loaded from pinned immutable source:
- `violence-district-shield-motion-rc25-module.lua`, ~566 lines
- `violence-district-abysswalker-crouch-rc24-leftctrl-module.lua`, ~419 lines

Existing preferences to preserve:
- Potassium autoexec **only** when `game.GameId == 6739698191`, without interfering with FERAL or Jailbreak.
- Right Shift opens/closes hub; **Left Ctrl** is crouch (never C); preserve RMB looking while hub open.
- Survivor player focus; smooth gameplay without freezes or input/camera/audio regressions.
- All ESP is **hollow outline / no fill**, small tags, health/team-based colour options and OFF/AURA/AURA+TAG selection.
- Correct killer username **plus MorphedKiller character name**, awake-zombie-only tags, generator tags disappearing when completed.
- Keep item-specific survivor assists (Twist of Fate, Flashlight, Parrying Dagger, Riot Shield), anti-AFK and auto skill checks if present. Do not claim a retained setting works if the native/server result is unverified.
- Keep colour controls, saved settings, live status, premium seven-page design, draggable/resizable window and native controls.
- Avoid unnecessary status micro-messages and repeated per-match analysis; batch changes after substantial evidence.

## 2. Required post-match evidence

Collect last VD private sessions; recover SHA256-verified payload, per-session manifest, build/version, end reason, event/drop/error totals and sampled health/velocity. Produce a chronological timeline (each event relative to its **own** session origin). Identify the following without guessing:

| Area | Evidence needed | Distinguish |
|---|---|---|
| Riot Shield | `RushResult` accepted, `RushStop` reason and time, `Charge`, `charged`, `killerstun`, observed horizontal speed, cooldown, native 3->4 constant readback | Local target vs actual server-approved duration/stun |
| Collision lock | post-stop remaining `RushVelocity`, attempted movement writes, physical speed, collision/stall guards, damage or lost control | Native effect vs our correction |
| Auto-pallet | arm input, candidate distance, killer attack, earliest prediction, request, native drop acceptance, `PalletState`, damage, stun, rejection | Late stun trade vs rejected interaction vs no attempt |
| Silent aim | client aim corrections, shot timestamps, server hit receipts, ghost hits, item/ranked/casual differences | Visually aligned vs registered hit |
| Auto parry | input, incoming swing, native parry request/ack, damage prevented, false triggers | Actual prevention vs animation |
| Auto skill checks | native success/perfect result and false positives, per minigame type | Successful check vs hub press |
| Auto-crouch | actual `MorphedKiller`, Dark Severance track, Left Ctrl press, native `Crouchingserver`, hit window, damage and stand-up | Requested press vs server-recognised duck |
| ESP and objectives | role classification, awake zombies vs team survivors, complete generators, windows/pallets, hooks, traps, gate progression | Correct native state vs stale outlines |
| Performance | frame-time spikes, event loop time, long-running connections, recorder file flush, memory allocations, errors and camera focus | Correlation vs cause |

If the recorder lacks data, add minimal **privacy-filtered, bounded** instrumentation for the **next** test and explicitly identify the evidence gap. Do not instrument all remotes or large per-frame dumps just to fill coverage.

## 3. Major overhaul research tracks

### A. Riot Shield — authoritative timing & reliable control
1. Compare actual 4-second burst attempts to server `RushStop`. The last verified charged bursts ended around **3.04–3.07 s**, despite prior 4 s local target. The rc.26 module attempts an exact inline 3->4 charged-timer patch; verify it via a readback and by a `charged` server end at >=3.8 s. If server rejects the extension, mark it **unavailable**, do not fake a timer.
2. Confirm accelerated normal rush ramp (3 s target), no unintended slow phase and no input/movement lock after collision with killer or wall.
3. Audit server-stop guard and 0.12 s physical-stall guard. Ensure true RushStop never leaves the extra controller writing into a stale constraint. Verify clean restored movement/camera.
4. Determine the real 1.5 s stun readiness limit; item owner UI must **not** claim a server stun until registered. Preserve the 50 s server cooldown accurately.
5. Shield-specific pickup save helper should use the *downed survivor's location*, real pickup animation timing and a transparent reachability estimate; avoid false precision.
6. Investigate perks/upgrades from up-to-date VD game descriptions and patch history; only include those with direct pickup-save/rush relevance. Cross-check live code and current patch data.

### B. Auto-pallet — trade prevention and legitimate action timing
1. Build a frame-by-frame order for last match's hit-through event. Prior example: dropped +63 ms, damage +217 ms, stunned +418 ms.
2. Keep native `SurvivorActions.startPalletDrop(ctx,point)` as the only drop mechanism. Verify the native interaction point and whether server must observe player alignment first.
3. Check if early prearm triggers on truly committed attack trajectories vs bait/backstep, false path reversals, vertical offsets, nearby but unreachable pallets and killer-through-wall movements.
4. Measure average/95th-percentile time from threat recognition -> native request -> accepted drop -> stun. Track false drops, wasted pallets and movement interruptions.
5. Do not forcibly change `PalletState` or guarantee a stun preceding a hit already accepted by server.
6. Distinguish 'extra interaction-search radius' (client lookup) from server-authorised true drop range.

### C. Weapon assistance — genuine outcomes
- Twist of Fate: target line, lead prediction, server hit registration, carry-save effects, unregistered 'ghost hit' diagnosis and ranked/casual parity.
- Flashlight: check beam direction, geometry, line of sight, client visual alignment and server outcome.
- Parrying Dagger: verify actual parry result & active block time; never conflict with other inputs or shield.
- Input arbitration: only one module should own a synthetic key at a time. Audit menu focus, text fields, Left Ctrl, Shift, M1, RMB and respawn; always release owned inputs on unload.

### D. Auto skill checks, vaults, movement, recovery
- Confirm perfect timing by supported minigame type; on unsupported game modes fail closed and log why.
- Preserve the "slow vault without Shift / fast sprint vault with Shift" semantics.
- Benchmark 2% haste and no-fall slowdown against server-accepted values; remove or label ineffective modes rather than stacking local-only effects or causing freezes.
- Keep anti-AFK scoped to intended game. No unrelated PC or driver changes.

### E. ESP and character/object identification
- Killer vs survivor team transitions, names and transformed zombie survivors; awake-only zombies and no dormant spam.
- Correct generator states, percentage, removal on completion; distinct vaultable window overlays (not huge parts), pallets, hooks, exits, traps, carry cues.
- Make outlines truly fill-transparent, per-category mode OFF/AURA/+TAG correct at every settings transition, cleanup when targets despawn/round resets and no duplicate billboards.
- Avoid expensive per-render-step world scans and per-object dynamic allocations. Use bounded caching, registry invalidation and regular but not constant update schedules.

### F. UI / UX / accessibility
- Visual QA on live Roblox at multiple resolutions; rc.26 design has passed source compilation, **not** actual in-game screenshot validation. Compare text clipping, row widths, footer, nav, resize corners, hover/selected states, save feedback and scroll thresholds.
- Preserve modern dark/gold identity, but optimise contrast and density, simplify status descriptions and avoid toggles that look active when unsupported.
- Validate all seven pages: Overview, Visuals, Combat, Movement, Shield, Camera, Theme.
- Ensure Right Shift opens/hides, RMB camera look is not blocked, Left Ctrl remains crouch, editable numerical fields work, slider values survive reload and no focus/cursor freeze.
- Add separate `Requested`, `Native patched`, `Server confirmed` or `Unverified` semantics for experimental shield and combat controls.

### G. Architecture and performance
- Audit all 4,110 base hub lines and both pinned helper modules, prioritising hot loops: `RenderStepped`, `Heartbeat`, `Scope` connection lifecycle, `Pallet.nearest`, ESP scans, `Assist.observeOutcome`, `ShieldSteer.step`, live status redraw and recorder flush.
- Bound per-frame time and allocations; instrument p50/p95/max frame delta and per-module invocation times. Track memory/instance count where Roblox exposes it safely.
- Ensure `Scope:destroy` disposes every connection, GUI and owned state on reexecute; test lobby->casual/ranked->death->lobby transitions and repeat joins.
- Change only game-level code. Do not alter AMD drivers/BIOS/Windows or audio routing.
- Keep reexecutions explicit; do not switch live hub mid-match as part of normal testing.

## 4. Quality gates for the next release

1. **Integrity:** baseline commit pinned; new candidate on branch; immutable modules and bootstrap; hash verified before installer; rollback preserved.
2. **Static:** official Luau compilation of entire hub and modules; no unexpected duplicate module paths; no other-game execute; no secret keys in logs.
3. **Unit:** deterministic saved-settings migration, pallet trajectory/feint and server-trade cases, cue-specific crouch, cooldown ranges, shield timer signatures, input release ownership.
4. **Integration:** module lifecycle, UI navigation and repaint, no stale hover/controls, latest records parsed with versions split.
5. **Live acceptance:** actual shield charged stop >3.8 s *if server permits*; no repeated movement stall; earlier non-trading pallet saves observed; native hit/parry/skillcheck outcomes. If unsupported, acknowledge and downgrade claims instead of falsifying.
6. **Reliability:** no new freeze/camera stuck/audio routing/false zombie classification; no worse performance than rc.26 baseline. Ideally lower per-frame work and error counts.
7. **Safety:** leave active match alone; install only after tests, preserve existing rc.26 fallback and FERAL/Jailbreak isolation.

## 5. Measurable targets, with caveats

Targets for analysis, not promises:
- Zero hub-sourced post-`RushStop` velocity writes and 100% release of owned synthetic input on menu hide/respawn/unload.
- Reduce pallet drop-before-damage but stun-after-damage trades compared to rc.24 baseline; avoid significantly increased wasted early pallets.
- Separate every 'ghost hit' from missing server event vs genuine geometric miss.
- Near-zero unnecessary work when relevant target/equipment absent, consistent performance in ranked/casual/lobby.
- UI readability at 1280x720 and 1920x1080; no clipping at min/max window sizes, with clear page hierarchy.

## 6. Sequenced implementation plan (do not do all at once)

**Phase 1 — Evidence and baseline:** latest rc.26 sessions already collected/verified; use Section 0A to map game state, examine true server receipts, identify regressions, read relevant native client code and current patch notes. Add only targeted missing evidence.

**Phase 2 — Critical bug fixes:** shield post-stop/collision first; pallet stun trade second; ghost-hit receipts, input conflicts and zombie classification next. Each fix in a small, independently testable commit.

**Phase 3 — Deep overhaul:** optimise high-frequency code, restore/strengthen defensive assists and visuals, improve UI runtime ergonomics based on actual screenshots rather than code alone.

**Phase 4 — Release:** run complete Luau/regression/QA suite, get accurate known-working vs experimental matrix, then install pinned next release to **VD-only Potassium autoexec** for *fresh joins*. Avoid mid-match full hub swaps unless explicitly requested.

## 7. Explicit unresolved questions for evidence, not user questionnaires

- Did the new rc.26 native burst constant actually patch in the next match, and if so, what time did the server end each charged rush?
- Does the collision guard restore the ability to move after a real `RushStop`, including killer-body contact?
- Do pallet early-prearm requests produce earlier stuns, fewer trades, and an acceptable wasted-pallet rate?
- Do UI controls remain readable and settings survive respawn/teleport? Was the rc.26 interface rendered correctly on the user's PC?
- Are any successful effects being overclaimed by local indicators?
- How much of each issue can be shown by private diagnostic logs vs needing targeted, low-overhead instrumentation?

## 8. Session handoff

The user **has already completed the rc.26 match** and the SHA-256-verified private results are linked in Section 0A. Do not ask the user to repeat project history or collect that match again. Start with the existing results, execute the comprehensive code/research/QA work, and implement a candidate release with tests, game-only installation and transparent server-verification limits. Update this plan with newly verified findings, not speculative claims.



---

## 9. rc.27 implementation and verified findings — 3 December 2026

This addendum records execution of the plan. The archived rc.26 sessions were
re-verified offline; **no second collection and no live hub replacement** was
performed. See `violence-district-hub/evidence/rc26-verified-summary.json` and
`tests/rc27_archive_audit.py` for a privacy-filtered, session-separated summary.

### Critical native-code findings

1. The rc.26 renderer signature selected numeric constant K59[3], which native
   Function 73 multiplies into its terrain ray direction. It was **not the burst
   timer**. Actual timing lives in renderer upvalues U7 (ramp) and U11 (burst),
   which the executor exposes as one-based slots 8 and 12. rc.27 checks the
   captured native profile and live root/constraint/remote/character identities,
   then patches only those exact slots. It never changes numeric constants.
2. The rc.26 readiness search could select the mutable attempt counter when it
   reached three. Function 75 uses one-based slot 5 for readiness and slot 8 for
   sequence. The third rc.26 request's subsequent sequence mismatch and later
   fractional sequences are consistent with this defect; historical logs do
   not directly identify the write, so causal attribution remains qualified.
3. One server-accepted attempt now owns at most one native constraint. A matched
   stop synchronously revokes correction ownership without restoration writes
   into velocity. Duplicate/stale/wrong-character events cannot reopen it.
   A lingering original constraint can invoke the verified native stop closure
   once after 250 ms; unrelated coast constraints are never adopted.
4. Native `wall` reasons remain `wall`. The latest pallet case was a clean
   observed outcome (74.3 ms accepted drop, 161 ms stun observation, no observed
   damage in its outcome window); the rc.24 trade is historical context.

### Implementation completed

- Both previously downloaded helpers are bundled into the deterministic rc.27
  source build. All rc.26 feature modules remain represented. New modules
  centralize input ownership, bounded timing metrics and the body-based shield
  guide. Existing versioned releases and the legacy default loader are retained.
- Shield telemetry separates requested targets, exact native patch readback,
  native Charge-to-server-stop receipt intervals and actual stop reasons.
  Geometry/contact evidence is sampled only near relevant contacts or events,
  capped per attempt, and omits player names and broad remote dumps.
- The pickup guide uses current native downed-health eligibility and the actual
  survivor body. It only identifies a carrier through an explicit physical link
  and native state. Pickup animation is observed by exact native asset identity;
  there is no invented pickup countdown, automatic rush or guaranteed-save ring.
- Gun assistance checks native safe origin and native-sized Blockcast geometry,
  preserving original aim when obstructed. Receipt association refuses ambiguity.
  Pallet decisions reject reversals, height/path failures and unsupported native
  interactions. Parry listeners and results follow the current character/item.
- Skill checks fail closed on unsupported contexts; fast vault requires actual
  Shift/native sprint eligibility; normal vault behavior remains available.
  Auto-crouch preserves Left Ctrl and the exact Abysswalker Dark Severance cue.
  Native action locks, typing, focus, death and unload release synthetic inputs.
- ESP is truly outline-only, with bounded reusable views, actual window-part
  edge geometry, completed-generator cleanup, round-reset zombie memory and
  player ownership precedence. Optional health colors preserve custom settings.
- Seven-page dark/gold UI has responsive layout, corrected numeric entry and
  page cleanup. Schema 4 preserves explicit OFF/custom settings and a recoverable
  saved-settings backup. Right Shift remains the default menu key; Left Ctrl
  is reserved for native crouch.
- Live labels redraw at 4 Hz; relevant native shield graphics at 20 Hz; frame
  critical controls remain synchronized. Native introspection is event-driven
  and sliced. Performance samples/quantiles and recorder queues are bounded.
- The release bootstrap checks universe 6739698191 before network or hub work,
  fetches an immutable commit, verifies SHA-256 before compiling, refuses
  tampered bytes, and passes the same immutable identity across teleport.

### Validation and release gates

`tests/validate_rc27.py` is the rc.27 release gate. It checks byte-reproducible
source/bundle output, official Luau compilation, actual mounted module tests,
whole-bundle fixtures, rollback hashes and repository isolation. The official
compiler is pinned to `97b2f4bf9cd935bed666f3e643a3b749b4d22f38`. CI retains the
exact JSON result and only publishes the versioned prerelease after success.

The Windows installer is separately tested before installation. It verifies
the pinned bootstrap and hub, requires the approved previous rc.26 hash,
atomically replaces only `VexedViolenceDistrictHub.lua`, retains verified
rollback bytes outside autoexec and verifies every other autoexec file unchanged.
Installation is for **future joins**; it does not inject or replace a live client.

### Explicitly unfinished live acceptance

- A genuine server-supported four-second charged burst and 1.5-second stun
  readiness have not been established. The last rc.26 charged receipt interval
  remains 3.147 seconds. A longer received interval is useful evidence but is
  not automatically an authoritative server timestamp.
- Ghost-hit elimination, actual post-wall movement recovery, and improved
  pallet/parry/weapon success rates need fresh gameplay evidence after joining.
  rc.27 observes these outcomes without reporting local action as server success.
- UI fixtures were inspected at 1280×720 and 1920×1080; these are **not live
  Roblox screenshots**. Live renderer/accessibility and extended ranked/casual
  soak validation remain unperformed.
- No claim of a live FPS gain or no performance regression is made. Work is
  structurally bounded and measured, but no comparable rc.27 match exists yet.

See `VD_RC27_RELEASE_NOTES.md` for the feature status matrix, research caveats,
validation commands, immutable release workflow and rollback instructions.
