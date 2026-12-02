# Violence District Hub — overhaul build specification

Prepared 2026-12-02 from the user's accepted interface direction and feature choices. This is the implementation specification for the next build, not a claim that the overhaul has been released or tested in a match.

## Baseline and authorization

- Source baseline: `016caea2fdebb409770db58ee37b966fc0ac2cc7` (1.1.1).
- Experience/universe: `6739698191`. Verified entry place: `93978595733734`; the collected Ranked match used the same universe. Guard by universe so all its lobby, public and Ranked places are covered, including future places in that universe.
- The user approved a compact charcoal/brass interface with top tabs, explicit visual OFF controls, one skill-check toggle, saved resizable dimensions and a quiet background diagnostic.
- The user requested automatic loading whenever they join Violence District. Install this with the overhaul release; installing the existing cursor-defective build is not the intended outcome.
- Existing authorization permits scoped retrieval of Violence District collector data into the user's private `GSVexed/chatgpt-minecraft-testlab` repository. Do not publish captured client code or telemetry in the public hub repository.
- Keep gameplay outcomes labelled experimental until measured in live play. Fixtures do not prove native rendering or server acceptance.

## Approved interface

Replace the large sidebar layout. Use a compact top header with Visuals, Assist and Camera tabs, restrained gold accents, readable controls and an appearance button. Auto pallet and Twist of Fate should be prominent on Assist. Keep technical diagnostics out of the normal menu.

Resize by dragging edges/corners. Save both dimensions and normalized position, with a readable minimum and bounds clamped to the current viewport. Resizing must reflow labels and controls; retain readable text. A small window may scroll its content while its header, tabs and hide control remain accessible. Restore dimensions on re-execution, respawn and subsequent sessions; adapt safely to a changed resolution. Right Shift remains the default show/hide key. Preserve clean unload and key rebinding.

Every visual category gets three explicit adjacent modes: `OFF / AURA / AURA & TAG`; use `OUTLINE` wording for players. OFF removes both its highlight and label. Do not depend on clicking a selected mode twice to discover OFF.

Keep settings editing simple: colour swatches/presets plus custom colours, strength, tag size, object distance and player distance. Move secondary appearance controls behind the appearance button instead of expanding the main window. Retain a small honest save indicator and retry after a real save failure.

## Cursor is a release blocker

The reported failure is general: executing the hub leaves a visible, freely movable mouse even after its menu closes. It is not limited to a lobby-to-match transition.

- Menu open: show and release the pointer immediately, including when the game ordinarily locks it.
- Menu closed: remove the hub's cursor control and restore normal game mouse-look without requiring right-click.
- Account for native modal-button side effects and camera code which may cache mouse overrides. Capture any restoration state before enabling a modal override. Do not keep restoring a stale free-cursor snapshot from a previous game state.
- Respect Roblox's own pause/menu cursor independently. This does not justify leaving the hub pointer active with its menu closed.
- Test initial startup with saved open and closed states, repeated Right Shift use, HIDE, resizing, Alt-Tab, respawn, lobby/match changes, re-execution and unload.

### Added during refinement

The menu remains visible during a held right mouse camera-look gesture; release restores the editing pointer. Respect native pause/text UI and isolate editing during that hold. Match the approved preview's typography, restrained chrome, tab indicators and grouped controls. Disable both scrolling and the scrollbar whenever the active page fits; re-enable only for real overflow after resizing or page changes.

## Visuals

| Target | Required presentation |
| --- | --- |
| Killer | Through-wall hollow outline, actual username above, optional carrying colour cue |
| Survivors | Through-wall hollow outlines, actual usernames above |
| Generators | Soft aura and optional replicated 0–100 percentage above the object |
| Pallets | Soft yellow aura by default |
| Windows | Soft, slightly darker yellow aura by default |
| Hooks | Soft aura, optional `HOOK` label, explicit OFF |
| Exit gates | Soft aura, optional label exactly `EXIT` |
| Deployed traps | Soft aura; do not highlight a held trap as deployed |
| Zombies | Soft aura, optional label exactly `zombie`; exclude players and preview rigs |

Reduce the default object fill from the current noisy presentation. Keep player outlines clear. Preserve state-colour controls, but use states actually exposed by the game, including `PalletState` and relevant collection tags rather than assuming generic attributes exist. Remove broken targets when confirmed; keep streaming recovery and deduplication.

The capture contains real `Window` models, `Bottom` parts tagged `window` and `VaultTrigger` parts tagged `VaultPoint`. The existing code already queries those tags, so absence of tags is not an established explanation for missing windows. Check transparency, chosen adornee, bounds, rendering and highlight-budget allocation in live data. Use a non-colliding, non-queryable visual proxy only when required; never change map collision or native transparency to make an aura visible. Highlight the actual sill or barrier the survivor vaults over, using its dimensions and orientation. The user clarified after rc.4 that the empty opening is not the intended target. Do not highlight a room or map ancestor.

Separate object and player distances to reduce scene clutter. Keep event-based discovery, bounded rendering and low-rate label refresh; prioritize players and nearby gameplay objects. No whole-world scan every frame.

## One Auto skill check control

Replace generator/healing/special switches with one `Auto skill check` ON/OFF setting. It covers generator, healing and supported special checks, including the observed King's Scourge repeats. Future trap-specific minigames require observed support; an umbrella label must not become a false promise of unknown minigames.

The user confirmed that generator explosions happened while the control was OFF. That run does not demonstrate failure while enabled. Verify input and native reported results with the feature ON before classifying it as broken or reliable.

Use the real active challenge, configured key, native best-result interval and lifecycle. Respect focus, text entry and physically held keys, support input fallback, and retire finished challenges. Keep attempts, native result submissions, acknowledgements and unknown outcomes distinct in diagnostics. Do not manufacture a perfect-result counter from an input pulse alone.

## Aim, movement and camera scope

- Twist of Fate silent aim: preserve manual trigger, item, charge and remaining arguments. Check the current killer, line of sight and the intended origin; use native direction calculations where applicable. Revalidate at the actual shot request.
- Flashlight assistance: preserve manual activation, range/fuel rules and normal camera aiming. Validate replicated facing, look and arm-pose routes separately from whether the server awards a blind.
- Ranked gun carry saves are not a promised feature. The captured loaded hit halved killer speed for about four seconds while carrying continued to a hook. Keep carry-save investigation and the carrying cue; do not label a slowdown as a save.
- Always fast vault, no fall slowdown and composed 3% haste remain included investigations/implementations. Retain native action locks, request identities and existing movement modifiers. Measure accepted movement and corrections in live play before claiming permanent server-recognized haste.
- Zoom unlock and editable maximum distance must survive the game's camera resets while preserving native item aiming and special camera states. Keep base FOV control and preserve-aim option. Test with the controls enabled; they were OFF by default in 1.x.

Do not add the previously excluded ammo/charge/cooldown helper, empty-shot/jam protection, vault readiness cue or shake reduction. A pause-all button and persistent Active/Waiting panel were left undecided and are not part of this agreed simple interface.

## Auto pallet: flagship feature, held activation

One ON/OFF control; holding left mouse arms it and releasing stops it. Normal item aiming/firing takes priority. Do not arm during hub interaction, text entry, unfocused play or an incompatible action/state. Do not interpret a held repair input as permission to interrupt a generator.

Use actual pallet state, a valid reachable drop side, the survivor's alignment/approach delay, killer height and movement, a bounded estimate of latency and any verified replicated attack cues. The captured client provides side selection, drop timing, native requests and acknowledgement handling. It does not provide the full server stun decision or another player's private input.

The user's clarified primary objective is joint: secure the stun before the killer's hit can land. Evaluate the estimated interval in which the pallet can contact the killer inside its impact area before a threatening attack reaches the survivor, including approach/drop delay and a margin for latency and uncertainty. When that interval is credible, choose a drop time within it. Treat resisting feints and timing a protective stun as parts of the same decision; do not force the user to choose one objective in advance. Current position can establish an opportunity without waiting for an attack animation.

Feint resistance: evaluate position within the likely impact area and short-horizon movement confidence; avoid committing on a shallow edge crossing extrapolated indefinitely. Rapid direction changes reduce movement-prediction confidence. Re-evaluate immediately before sending a request. Once a request is sent, treat it as committed rather than claiming it can be unsent.

For an observable incoming attack, consider its verified profile and time-to-impact as well as the pallet's drop delay. Different swing/lunge profiles require separate validation. A close killer alone is not proof of a stun, and an animation observed locally may arrive too late to prevent a server-registered hit.

Use the game's pallet action/request path and acknowledgement lifecycle, one outstanding attempt at a time. Confirm accepted drop, pallet state, damage and observable stun separately. Retire attempts on rejection, destruction, respawn or lost availability; never spam drop requests or silently warp the survivor.

A defensive drop is the planning fallback when a credible shared timing window cannot be established before an imminent hit. It is not a substitute for pursuing the joint objective when both are feasible. Keep this internal to the single Auto pallet control, and tune confidence/margins using live evidence. Measure protective stuns, avoided hits, damage trades and unnecessary drops separately. Some positions, attacks or latency conditions may offer no successful shared window; no promise of inevitable stuns or zero damage against all attacks.

### Added during construction: modest pallet reach allowance

The user requested a small distance allowance to make edge-of-range drops more cohesive. Try the ordinary native search first; investigate at most one extra stud only after that search fails. Include the approach delay, keep the actual survivor position and movement in the request, and disable the extension for a pallet after rejection. Do not advertise guaranteed acceptance or change global game collision/position.

## Quiet diagnostic included with the overhaul

Automatically start a small, game-scoped recorder alongside the hub. No menu, in-game decompilation, bytecode exports, heap scanning, unrestricted key logging, chat capture or repeated whole-world snapshots.

Record only relevant hub/game evidence:

- Version, place and session identity; exact relevant feature settings and capability failures.
- Pallet availability/side/geometry, nearby killer motion, supported attack cues, decision reasons, request/ack timing, confirmed state changes and health/stun observations.
- Shot/beam target selection and submissions, with actual observable outcomes distinguished from assumptions.
- Skill-check start/type, timing, key attempt, native result and any independently observed outcome.
- Menu visibility, mouse icon/lock/modal states around transitions, camera limits and native override states.
- Window/target discovery, render eligibility, transparency/bounds, budget exclusions and streaming changes.
- Recorder processing time, throttling, queue sizes, dropped/coalesced records and storage failures.

Use cheap event recording and sparse ordinary samples. Keep a bounded pre-event ring and short, detailed bursts around relevant interactions. Batch small writes into numbered parts with a recoverable manifest. Use finite-number/string sanitization, integrity checks, bounded RAM and disk, failure isolation and automatic performance backoff. Prioritize decision/outcome records over idle samples. Report omissions honestly rather than silently claiming a complete trace.

Flush on unload, teleport and completion. Do not mistake round-cleanup death flags for an actual elimination. Match/session summaries must survive failed final writes through earlier checkpoints. A recorder failure must not stop gameplay or grow a queue without bounds.

New diagnostic filenames/manifests need an explicit private retrieval adapter: the existing v2 collector pickup has strict schema/prefix checks and cannot automatically read an arbitrary new format. Adapt and test that workflow before advertising automatic retrieval as ready. Scope reads to named diagnostic files, reject path traversal/reparse points/corruption, keep raw contents out of job logs and transfer only to a fresh branch in the same approved private repository. Retrieval happens after the user reports finishing; do not run a continuous PC polling task.

## Automatic loading and installation

The previous Jailbreak installer establishes the configured route: `%LOCALAPPDATA%\Potassium\autoexec`. It installed one specifically owned file. Reuse that narrow pattern for a separate Violence District bootstrap, leaving other games' scripts and settings alone.

1. Wait for the game to load, then return immediately unless its universe is `6739698191`. No hub UI, input/camera changes, network fetch or diagnostic files in other experiences.
2. Use a per-client/session single-flight guard. Autoexec plus a queued teleport handoff must create one hub and one diagnostic recorder, not repeated re-execution.
3. Load the reviewed current overhaul release, with a short bounded retry policy. A download failure should not become an endless background loop or silently execute unrelated/stale content.
4. Restore the saved menu visibility, size, position, feature modes and values. A saved closed menu must never briefly steal and retain the mouse.
5. Handle lobby-to-match, match-to-lobby, normal/Ranked transitions, rejoin and respawn. A teleport fallback must also run the same universe and duplicate guards.
6. Clean unload stays unloaded for the current client; a background retry must not resurrect it. The next new Violence District client can load normally.
7. Install only when the overhaul release is published and verified. Back up an existing recognized owned bootstrap, refuse an unrecognized collision, write atomically and verify the exact installed bytes. Verify a real subsequent join, not just successful file creation.

Automatic execution depends on Potassium being running and attached to Roblox; verify its normal auto-attach/auto-execute behaviour during release testing. Do not claim an autoexec file can execute before attachment, and do not silently add a Windows startup service/task.

## Configuration migration

Preserve exact saved OFF states, modes and custom values. Unifying checks is an intentional exception in shape: migrate an existing unified value if present; otherwise derive it from whether any old check toggle was ON. All old check flags OFF becomes the unified flag OFF. Once migrated, store only the unified setting.

Apply the newly requested stock pallet/window colours and quieter stock aura style without overwriting deliberate custom colours. Add size, independent visual ranges and new features using explicit defaults. Document fresh defaults rather than relying on an illustrative UI preview as proof of enabled features. Keep primary/backup recovery and debounced save flushing.

## Release gates

- [ ] Actual native cursor release on close; no right-click requirement or persistent hub pointer.
- [ ] Resizing/reflow, edge bounds and saved dimensions work at practical resolutions.
- [ ] Every target can explicitly turn fully OFF; yellow pallets and darker-yellow windows render cleanly in a live map.
- [ ] Unified checks pass with the feature ON; disabled checks send no synthetic input.
- [ ] Camera settings work while enabled, after respawn, after aiming and after transitions.
- [ ] Auto pallet handles feints, approach delay, both sides, different heights, wrong targets, attacks, rejection and held-input conflicts; validate its joint stun-before-hit objective and distinguish protective stuns, defensive drops and damage trades from mere requests.
- [ ] Aim and movement features receive separate live outcome checks, with unresolved cases clearly marked.
- [ ] Recorder overhead/storage are measured, recoverable checkpoints validate and private retrieval passes a synthetic self-test before a real export.
- [ ] Autoexec works on a real fresh join and a teleport; double launch produces one instance; other games receive no effects; clean unload does not restart itself.
- [ ] Configuration migration preserves choices; full cleanup restores owned state without removing later owners' hooks.
- [ ] Publish a versioned release, verify its hosted bytes, then install the checked bootstrap and verify it. Keep a known versioned rollback available.

The build specification is ready. Cursor behaviour, exact rendering, native input and server-accepted gameplay are live validation work, not additional promises that can be established through design discussion alone.


## rc.5 requirements confirmed after the first rc.4 Ranked match

The user authorized delivery and automatic installation of the improved build. Preserve exact saved settings and the verified rc.4 camera repair and perfect-check input timing. The window marker follows the actual vault surface, not a generic opening rectangle.

Add one saved Auto parry toggle. It remains dormant without the current character's usable Parrying Dagger, yields to native readiness, cooldown, silence, health and actions, and coordinates with Auto pallet. Use observed melee animation cues and native controller/input paths; do not instantiate a duplicate native item client. Distinguish attempted input, native request, server result, ParryLands and damage. Actual timing across attack profiles remains a live validation gate.

Fix the protected-menu read on the pallet action path. Add direct native gun direction and controller fall-report adapters, actual flashlight-light observation, and a narrowly whitelisted FireServer bridge for native colon dispatch. The bridge must delegate unknown methods immediately and use the saved typed FireServer for matched packets so nested calls cannot corrupt native method selection. Install only after a real round starts.

For unexplained running stops, record intent, velocity, action/slow/lock state and native controller targets. Native recovery may request the controller's own desired speed only after its lock validator says movement is allowed; never force through an anchor, action, slow or movement restriction.

Expand the menu-free recorder with per-feature coverage, native feedback, bounded error stacks, isolated sample groups, short contextual bursts and match-tail summaries. Keep primitive menu caches out of native callbacks, deduplicate the pre-event ring, report sample errors separately from queue drops, and retain validated checkpoints. The rc.5 per-session cap is 16 MiB with four recent sessions where deletion APIs exist; reserved important events and explicit omissions remain required. Update and self-test private retrieval bounds before installation. No in-game decompilation or unrestricted key/chat/remote logging.


## rc.6 follow-up requested after the rc.5 match

The user changed haste from 3% to 2%. Preserve the existing boolean preference and compose the native multiplier by 1.02. The user also requests an actual slow vault without holding sprint: force eligibility only when the native snapshot is sprinting; preserve the native walking action flag.

The recorded pallet approach exposed a fixed entry horizon shorter than the estimated drop delay at higher latency. Use a bounded horizon matched to delay, with stricter confidence/history for longer projections and the same reversal safeguards. Permit an earlier defensive fallback for a recognized imminent swing on the approach lane. Record damage before the request separately from damage afterward. A drop/stun alone must not be described as protection from an earlier hit.

Exclude normal hooked/anchored restrictions from unexpected-stop detection and record bounded frame gaps. The user used Twist of Fate; other item outcomes remain untested for this match.
