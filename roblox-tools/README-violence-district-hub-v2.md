# Violence District Hub 2.0.0-rc.3

Release candidate for the agreed overhaul. Local fixtures validate code paths, not Roblox rendering or server acceptance. Live validation is recorded separately below.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/main/roblox-tools/violence-district-hub-v2.0.0-rc.3.lua"))()
```

Right Shift opens/closes the charcoal/brass menu. Drag the header to move it; drag an edge or corner to resize it. Size, position, visibility and feature choices save automatically. While the menu is open, hold right mouse to look around and release it to return to editing. Scrolling and the scrollbar switch off whenever the current page fits. Appearance contains colours, aura strength, tag size and independent player/object ranges. Every visual row has an explicit OFF option. Players use hollow through-wall outlines and actual usernames; object tags stay above their targets. Transparent window openings use non-physical adornments without changing map parts.

Assist has one Auto skill check switch, Twist of Fate silent aim, flashlight assistance, hold-left-mouse Auto pallet and the movement options. The survivor camera explicitly suppresses normal zoom input; the enabled zoom setting now supplies real wheel input through that native input module, as well as maintaining the distance limit. Turning a feature on is distinct from its live gameplay outcome being proven. Existing saved OFF choices stay OFF; new assistance/camera controls also start OFF. The old three check switches migrate to one switch: any previously ON means ON, all OFF means OFF. Configuration keeps the existing filename, primary/backup recovery and schema migration. Old stock pallet/window colours and strength migrate to the quieter yellow palette; custom colours remain.

Auto pallet uses native drop-side selection and the native action/request lifecycle. It considers an estimated contact interval, approach delay, measured network ping, short-horizon motion, reversals and available replicated attack cues. The primary decision seeks a stun before an incoming hit; an imminent observed attack can trigger a defensive fallback. It does not intercept other players' private input or know the full server stun calculation. Known attack animation cues currently cover the captured Abysswalker; position/motion planning remains available for other killers. This is a live-tuning candidate, not a guarantee against every killer or attack.

A one-stud edge allowance is attempted only when the ordinary native search fails. Requests retain the actual survivor position and movement. The extension is disabled for a pallet after rejection. Input is ignored while the menu, text entry, native UI, an active interaction, item aiming or an incompatible state owns it. Releasing left mouse disarms. A pending request cannot repeat; an unconfirmed/rejected drop requires release before another attempt. Accepted drop, stun and damage are recorded separately. No stun counter is fabricated from a request.

The quiet recorder runs alongside the hub without a menu, decompilation, bytecode export, heap scans or chat/key logging. It writes small numbered JSONL checkpoints with checksums and a recoverable manifest. Queued write batches are detached before executor I/O, so events arriving during a yielded write cannot be consumed by an older batch. Queues are bounded to 384 events and a 24-sample ring; sampling/writes back off under load. Storage is capped at 8 MiB per session and four recent sessions when the executor exposes listing/deletion. If those APIs are missing, only the per-session cap can be enforced. Oldest owned sessions rotate; no promise of indefinite retention. Storage failures stop recording after bounded retries and do not stop the hub. It flushes on teleport/unload and records round flags without treating cleanup death flags alone as elimination.

The private retrieval adapter validates identities, schema, game, counts, sizes, checksums and path safety. It collects up to four recent sessions so a match-to-lobby transition does not hide the preceding match. Retrieval occurs after the user reports finishing, into a fresh branch of the already approved private helper repository. The adapter's Windows synthetic test passed on 2026-12-02, including corruption/traversal/bounds rejection and backup identity. No actual match diagnostics were retrieved during that test.

The bootstrap checks universe `6739698191` before fetching or changing anything, covers all places in that universe, and uses a per-client duplicate/unload guard plus queued teleport fallback. Potassium must be running and attached. The scoped installer uses the existing Potassium autoexec directory and verifies a bootstrap pinned to the reviewed hub commit. It changes no other game's file or Windows startup task. The installer verified the exact installed bytes on 2026-12-02. A subsequent user-reported fresh join was inspected without loading or changing the hub: rc.2 was running with one menu instance, the correct session guard, and a queued teleport fallback. Further Ranked/public teleport coverage remains a live gate.

## Validation

`python roblox-tools/violence-district-hub/build.py`

`python roblox-tools/violence-district-hub/tests/run_tests.py --luau /path/to/luau`

Fixtures run the actual bundle and cover migration/false values, UI callbacks, resizing and bounds, cursor ownership and native-menu yielding, transparent window fallback, OFF cleanup, aim argument preservation/LOS, native input/result timing, repeated checks, camera ownership, movement patch cleanup, streaming, pallet conflicts/request/ack/outcome/reach/rejection, recorder serialization/limits/failure/draining, and bootstrap duplicate/other-game/unload behaviour.

Live lobby startup of rc.2 succeeded on 2026-12-02 without reported errors. Native camera-input and pallet adapters attached, recording was enabled with no failures/drops, and the current resized Assist page reported no clipped text. The lobby's free pointer restored correctly. The fresh-join inspection also observed the open menu temporarily locking/hiding the pointer during a right-mouse hold, and scrolling disabled on a resized page whose content fit. Actual camera rotation and in-round mouse-look still require the user's live confirmation. Pending live gates: cursor and rendering in Roblox; an enabled skill check in a round; camera resets/aiming transitions; accepted movement changes; gun/flashlight outcomes; pallet timing, both sides, different killers and edge reach; measured recording overhead; Ranked/public teleport autoexec. Ranked gun carry saves remain unpromised: the captured earlier shot slowed a carrying killer but did not release the survivor.

Versioned 1.x files remain available for rollback, but 1.1.1 has the reported cursor defect. This candidate should be evaluated by itself so overlapping automation does not obscure results.

Generate the pinned bootstrap only after verifying the hub at an immutable commit:

`python roblox-tools/violence-district-hub/build.py --bootstrap-ref 94cfcf95cfc86bc0670ac1caf2eb953c564d5004`

## Ranked lobby compatibility repair

The Ranked entry place exposed a separate native menu bootstrap failure before its controllers initialized. rc.3 moves the overlay into the executor's protected UI host/CoreGui, defers gameplay module loading and input hooks until a real round, and yields camera/FOV control in lobbies. Settings remain editable and saved before the round. Remote interception now uses the typed FireServer method and never installs a global namecall dispatcher hook. An inert forwarding method hook can be reused after unload so cleanup does not erase later third-party hooks.

Fixtures reproduce a cold lobby, check that no native gameplay modules or network/camera changes occur, preserve native first-ScreenGui discovery, and then verify delayed attachment when a round starts. These changes remove avoidable interference; the precise cause of the original native startup exception was not conclusively isolated by the later method probes.

The rc.1/rc.2 URLs on main are retired forwarding loaders so a previously queued teleport cannot reintroduce either incompatible startup. Their original complete sources remain in their immutable release commits. The current alias and installed bootstrap target rc.3.

The replacement loader was installed and its exact bytes verified. The failed native Ranked startup was recovered in the existing lobby, then the user performed a fresh Ranked-lobby entry and confirmed that the menu, perks and items looked normal. This validates the reported lobby regression; match-only movement/aim/pallet/skill-check outcomes remain separate tests.
