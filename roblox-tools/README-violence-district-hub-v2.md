# Violence District Hub 2.0.0-rc.6

Updated after the rc.5 Ranked match. The user reported normal camera behaviour and perfect skill checks, but a pallet execution failure, intermittent running stops, unsuccessful fall-slowdown removal and uncertain flashlight assistance. This build addresses those paths and expands runtime evidence. Local fixtures validate code paths; new native/server outcomes still require live confirmation.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/main/roblox-tools/violence-district-hub-v2.0.0-rc.6.lua"))()
```

## What changed

- Window auras now follow the actual vault surface dimensions and position rather than a fixed rectangle above it. No map collision or transparency is changed.
- Pallet decisions use plain saved menu state instead of reading protected hub GUI inside the native action path. Native action failures include a stage and bounded stack; unfinished attempts release their shared action reservation. Native side selection, one outstanding request, feint handling and the bounded one-stud allowance remain.
- Gun aiming has a direct adapter at the native aim-direction calculation. It preserves manual firing, charge/item/request arguments and native muzzle-origin calculations.
- Flashlight assistance also discovers the current character's real flashlight and observes its SpotLight state. It can aim native facing/arm pose without depending on an intercepted activation. Replicated look assistance uses the scoped dispatch bridge when available. Manual activation, fuel and server blind rules remain native.
- The scoped remote bridge covers explicit known RemoteEvent identities in a real round. Unknown native methods immediately use their original dispatcher; matched FireServer requests use the saved typed method so nested operations cannot change which native method runs. No such hook is installed in a lobby. An installed adapter and an observed request are recorded separately.
- No fall slowdown has a scoped native-controller fall-report proxy plus a fall-only local state adapter. Unrelated action and killer slow sources are preserved.
- Haste now composes the native multiplier by 1.02, as requested after the rc.5 match. Base walk/run become 10.2/17.34 before other modifiers. The first rc.4 match measured 10.3 walking, 17.51 sprinting and corresponding local movement. This is evidence of local movement, not proof of permanent server authority.
- Running-stop monitoring captures actual move intent, velocity, action/slow/lock flags and controller targets. A stranded zero target may request the controller's own desired speed only when its native lock check permits movement. No forced movement through rooted, anchored, action or slow states.
- The camera repair and working perfect-check timing are retained.

## Follow-up changes after rc.5

- Haste is now 2%, preserving its saved ON/OFF state and other native modifiers.
- Fast sprint vault assists only a native sprinting snapshot. Walking vaults remain slow and native action flags/request identities are preserved.
- Pallet prediction now considers a bounded delay-matched contact horizon. Longer predictions still require stronger trajectory confidence/history and reject reversals. An observed incoming swing can trigger the defensive fallback earlier in the approach lane instead of waiting for the old seven-stud threshold. This improves the captured timing case, not a guarantee against every server hit.
- Health changes are timestamped immediately. Pallet outcomes distinguish damage shortly before the request from damage after it, avoiding a misleading clean-stun label when a hit has already registered.
- Hooked/anchored and other known movement restrictions are excluded from unexpected-stop detection. Frame gaps over 100 ms receive bounded contextual traces.

## Auto parry

One saved ON/OFF control, initially OFF. Once enabled it stays enabled across loadouts and remains dormant without a usable equipped Parrying Dagger. It uses an existing native controller when observed, otherwise the configured native item input. It never creates a second ParryClient.

It requires an observed supported melee attack, suitable range/height/facing/visibility and an eligible native action state. A nearby killer or held lunge alone is insufficient. It respects native readiness, silence, cooldown/resolution and server feedback, and shares action ownership with Auto pallet. Replaying the same native animation track can rearm a later attack; a current attempt cannot repeat. Removing the item disarms without changing the saved toggle.

Native dagger use briefly restricts movement. False triggers therefore matter. Actual parry success, server cooldown, ParryLands, damage and request observations are recorded separately. Unknown attack types, server timing and different killers remain live validation work; this is not a guarantee of every parry or zero damage.

## Interface and persistence

Right Shift opens/closes the compact charcoal/brass menu. Drag the header to move it and edges/corners to resize it. Dimensions, position, visibility, colours, visual modes and feature settings save automatically. Existing OFF choices and custom values remain unchanged. New Auto parry starts OFF and saves normally after being enabled.

While the menu is open, hold right mouse to look around and release to resume editing. Scrolling is disabled whenever a page fits. Appearance contains colours, strength, tag size and separate player/object distance. Every visual category offers explicit OFF / AURA / AURA + TAG modes; players use hollow outlines and actual usernames.

Skill checks use one switch covering generator, healing and supported specials. Requests/results are observed without replacing the confirmed perfect input timing. Ranked gun carry saves are not promised: the earlier captured charged hit slowed the carrying killer without releasing the survivor.

## Higher-coverage quiet diagnostics

The integrated recorder has no menu, in-game decompilation, heap scan, bytecode export or broad key/chat/remote logging. It records settings, availability, blocking reasons, actions, native requests, feedback and actual outcomes separately. Per-feature coverage summaries explicitly retain unobserved/disabled states.

Movement flags, action transitions, slow events, fall landings, unexpected stops, native speed targets, camera/subject/focus, aim/beam feedback, pallet/parry attempts and skill results supplement sparse ordinary samples. Short detailed bursts preserve relevant context. Error stacks are bounded and repeated errors counted. Character, camera and input sample groups fail independently; processing failures are distinct from storage errors or queue drops. Pre-event samples are deduplicated.

Writes remain batched into immutable, checksummed JSONL parts with primary/backup manifests and final/match-tail summaries. Limits: 384 queued events, 24 pre-event samples, 16 MiB per session and four recent sessions when listing/deletion APIs exist. Important events take priority; backoff and omissions are counted. If deletion APIs are unavailable only per-session bounds are enforceable. No promise of indefinite retention or complete evidence of unused items/encounters/private server logic.

Retrieval uses the existing approved private repository, validates identities/schema/counts/bounds/checksums and transfers only named diagnostic files to a fresh branch after the user reports finishing. Raw diagnostics and captured game code stay private.

## Validation and automatic loading

```sh
python roblox-tools/violence-district-hub/build.py
python roblox-tools/violence-district-hub/tests/run_tests.py --luau /path/to/luau
```

The suite executes the real bundle against fixtures. Regressions include native colon calls bypassing a typed hook, unrelated-method preservation, nested-call dispatch, direct gun/fall/light paths without remote hooks, protected GUI failure on a planned pallet action, shared-action parry/readiness/cooldown/result handling, reused attack tracks, item removal, contextual movement stalls and native-only recovery. Existing migration, rendering/OFF, resize/scroll/cursor, native camera failure isolation, perfect generator/healing/special checks, pallet request/ack/outcome/reach, storage/draining, streaming, other-game guards, third-party hooks and unload cases remain.

The bootstrap checks universe 6739698191 before fetching or changing anything, waits for attachment/game loading, guards against duplicates and queues the same release across teleports. An owned autoexec file in Potassium is the only installation target; recognized predecessors are backed up and exact bytes verified. No other game's file or Windows startup service is changed. Potassium must be running and attached.

For an immutable reviewed hub commit, build the pinned startup file with:

```sh
python roblox-tools/violence-district-hub/build.py --bootstrap-ref <verified-hub-commit-sha>
```

A successful file installation does not prove a fresh join, rendering or server-accepted gameplay. Installation and live checks are reported separately.
