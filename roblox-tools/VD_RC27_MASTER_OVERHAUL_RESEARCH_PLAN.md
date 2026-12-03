# Violence District — Full Research, Reliability and UX Overhaul
**Preparation document — 2026-12-03**  
**Working base:** `v2.0.0-rc.26` from `vd-rc26-premium-ui-overhaul-20261203`.  
**Status:** research-only preparation. No live changes or new autoexec installed by this document.

## 0. Operating requirements

The user is playing a **new match with rc.26**. Do **not** re-execute the full hub, mutate the live script, reset the client, change Potassium autoexec or capture partial match artifacts during the match. Wait for the user to say the match has ended, then collect the local **VD-only** diagnostic sessions via the existing Windows private self-hosted runner and GitHub private transfer. No need for the user to perform manual collector steps.

The previous match included **a mid-match rc.23 -> rc.24 full-hub replacement**. Treat session boundaries as authoritative. For this new match, examine session start and shutdown reasons; only call a trace `rc.26` if its manifest confirms it. Match records may contain partial sessions or restarts; never merge timestamps from unrelated capture epochs. Preserve every raw capture independently for offline audit.

No claim of server-accepted outcomes based solely on client UI, local animation or a remote request being sent.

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

**Phase 1 — Evidence and baseline:** after user's current match ends, collect and verify the newest rc.26 sessions, map actual current game/version, identify regressions, read relevant native client code and genuine patch notes.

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

When the user says the new match is complete: **do not ask them to re-explain this project or supply screenshots as a first step.** Start the existing VD-only private runner collection, inspect per-session manifests, analyse after the match and return a prioritised evidence-based fix list. This file is the persistent planning checklist for the next full hub overhaul and should be updated with verified findings rather than speculative additions.
