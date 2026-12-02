# Violence District Hub 1.1.1

Self-contained Potassium/Luau client build for universe `6739698191`, developed against the user's verified place-version 11007 capture. It returns before creating UI, hooks or files in other games. No in-game decompilation, heap scanning, third-party UI library or background PC task is used.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/main/roblox-tools/violence-district-hub-v1.1.1.lua"))()
```

Right Shift opens/hides the compact menu. The key is changeable. Hiding the menu leaves enabled features running. Re-execution first retires the previous hub instance and restores the saved preferences. A new Roblox client/server session still needs the loader executed again.

## 1.1.1 menu cursor fix

Opening the menu immediately shows and unlocks the mouse pointer, with a modal menu button and a late render update to recover if the game relocks it. Right Shift, HIDE and unload restore the mouse settings from before the menu opened. In a match that returns the hidden, locked cursor; in a lobby or game menu it preserves an already-visible cursor. The same handling applies to saved menu visibility on startup and re-execution.

The integration fixtures cover mouse visibility/unlock, game lock recovery while the menu is open, both closing paths, existing visible cursors and restoration during unload/re-execution. Native rendering still requires live validation.

## 1.1 usability and reliability update

- All controls fit on their page without scrolling. Colours & Style has a sidebar shortcut and two compact colour columns.
- Colour swatches offer eight quick presets, alongside the existing custom hex fields. Sliders have larger click areas and editable numeric values.
- A small save indicator shows pending edits, successful saves or a clickable retry after a write failure. Deferred edits flush after an idle moment, on focus loss, hiding the menu or unloading. The existing schema and settings filename are retained.
- Skill-check input requires Roblox focus, releases owned keys on focus loss and tries native virtual keyboard input if an executor keyboard call fails. Physical held keys are respected. These guards do not change the user's selected settings. Without a focus query API, one observed game focus/input event is required before synthetic input begins.
- Current teams take priority over stale RankedRole attributes. Returning to spectators removes player visuals; a deployed trap carried back into a character loses its aura until deployed again.
- Known remote replacements retire old observers. Completed challenge types stop masking later checks. Flashlight network requests recheck visibility instead of reusing the short render cache, and reused hooks receive the same ownership-aware unload cleanup.

## Included

- Killer and survivor outlines visible through walls, with actual usernames. Players have no filled silhouette.
- Soft object auras for generators, pallets, windows, hooks, exits and deployed traps. Zombie discovery uses positive names/tags/attributes and excludes real players and viewport previews.
- Two adjacent controls per category: outline/aura alone, or outline/aura with a tag. Selecting an already-active mode turns it off.
- Generator percentages above their bounds, using the replicated 0–100 progress directly. Exit text is exactly `EXIT`; zombie text is exactly `zombie`.
- Configurable colours, intensity, label size and distance. State colours are applied only when a corresponding replicated state is available. The carrying cue changes the killer's outline colour.
- Zoom unlock, editable maximum zoom distance and base FOV, with the option to preserve temporary native aiming FOV.
- Experimental gun silent aim, flashlight beam assistance, generator/healing/King's Scourge checks, fast-vault requests, landing-report filtering and a native 3% speed multiplier.
- Map/character/streaming recovery, guarded module patches, re-execution cleanup and clean unload.

First-load visual defaults are enabled; assistance and custom camera changes start off. Subsequent executions preserve the user's exact saved on/off states, visual modes and values. Settings are stored by the executor in `VEXED_VD_HUB_CONFIG_v1.json` with a `.backup` file. A backup is tried if the primary is unreadable. A write failure is surfaced instead of silently claiming preferences were saved.

## Assistance scope and live validation

This release passes local mock integration tests. It has not yet been executed and verified in the user's live match. The following controls are implementations to test, not claims of guaranteed server outcomes:

| Control | Implemented client path | Live limitation |
| --- | --- | --- |
| Twist of Fate silent aim | Adjust the direction in the existing shot request; keep the item, charge tier, trailing arguments and manual trigger intact. Use the native aim calculation where available. Select the on-screen killer inside the chosen radius with an obstruction check. | Server hit validation still applies. No automatic firing, ammo, cooldown or jam changes. |
| Flashlight beam assist | While the user activates the flashlight, aim the character-facing request, look direction and available R6 shoulder pose at the killer's head without assigning the camera CFrame. Stop/restore when use ends. | Blinds, facing requirements, range, fuel and carry-save rules remain server decisions. The look/beam route needs a live flashlight test. |
| Perfect generator/healing checks | Observe the actual visible challenge, wait near its best-result interval, centre the pointer inside that interval and pulse the configured native input once, while Roblox is focused. | Requires a working executor/native input API. Server acceptance has not been measured. |
| Special checks | Handle the separate King's Scourge session and repeated goals. | An unseen trap-specific minigame is not implemented or presented as proven support. |
| Always fast vault | Request native sprint/fast traversal while retaining the action/request-ID path and movement-lock check. | Shared/server traversal validation may still reject or correct the request. |
| No fall slowdown | Filter the local survivor's known landing report while enabled. | Does not establish removal of an independently enforced server penalty or an already active debuff. |
| 3% haste | Compose `1.03` with the native movement getter instead of replacing other speed sources or repeatedly assigning WalkSpeed. | Actual accepted movement requires live measurement. |

In the recorded Ranked match, a loaded gun hit coincided with the killer's speed multiplier halving for about four seconds while carrying continued until hooking. This build does not claim the gun forces a Ranked carry save. Reliable saves remain a research question; the flashlight must be evaluated separately.

Trap and zombie visual adapters are implemented but were not validated against a live deployed trap or zombie in the captured Abysswalker match. Streaming is enabled in this game: an object must currently exist on the client to render its live aura or percentage. Cached locations are not presented as live values.

The initial test should use this hub on its own so that overlapping aim/input/camera automation can be evaluated without a second hub changing the same state. Cleanup preserves later module/metamethod hooks from other scripts rather than overwriting them.

## Deliberately absent

The user excluded the ammo/charge/cooldown helper, empty-shot/jam protection, fast-vault readiness cue and camera-shake reduction. None is silently enabled. A separate pause control and persistent Active/Waiting panel were left out of the initial simple interface; settings persistence does not depend on them.

## Build and verification

```sh
python roblox-tools/violence-district-hub/build.py
python roblox-tools/violence-district-hub/tests/run_tests.py --luau /path/to/luau
```

The test harness executes the real bundle with deterministic Roblox/API fixtures. It checks config normalization, primary/backup recovery, saved false/OFF values, actual UI mode/page/numeric callbacks, above-object percentages, player outline rendering properties, correct usernames, deployed-vs-held trap filtering, NPC-preview exclusion, exact gun/flashlight argument routing, obstruction checks, native best-window input for generator/healing/repeated checks, composed haste, movement locks, idempotent delayed module setup, camera ownership, re-execution, streaming recovery, wrong-game isolation, later-hook preservation and unload cleanup. It does not simulate a Roblox game server or prove live gameplay acceptance.

The 1.1 checks also cover page extents, colour selection and popup disposal, enlarged slider interaction, saving interrupted edits, Alt-Tab guards, releasing owned input, failing executor API fallback, preserving held keys, write failure/retry, stale roles and retired/replaced remote observers. These exercise callbacks and layout bounds in fixtures; native Roblox rendering and live match outcomes still require validation.

The hub creates at most 96 of its own highlights and destroys inactive ones to release slots. Roblox documents a client limit of 255 including disabled highlights: [Highlight API](https://create.roblox.com/docs/reference/engine/classes/Highlight). Target discovery is based on collection tags and lifecycle events, plus one yielding NPC discovery pass; the whole workspace is not rescanned every frame.

Read-only own-hub inspection is available through `getgenv().VEXED_VD_HUB:GetReport()`. This returns version, capability and action counters plus bounded error counts; it does not create an in-game diagnostics panel or upload telemetry.
