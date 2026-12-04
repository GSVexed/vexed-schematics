# Vexed Ink hub v1.0.0

Run once in Ink Game's lobby:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/main/roblox-tools/ink-game-hub-v1.0.0.lua"))()
```

**Right Shift** opens and closes the menu. The window is compact, draggable and scales down for smaller screens. The menu uses Roblox's modal mouse behavior, allowing the normal right-mouse camera interaction. Preferences save locally when the executor's file APIs are available. A second execution brings the existing menu forward.

## Features

| Feature | Behavior |
| --- | --- |
| Auto fight / QTE | Sends the requested E/F/R/Q key during the current HBGQTE acceptance window. Covers Power Hold and other duels routed through that same QTE system. Handles overlapping prompts, recycled buttons, hidden/failed prompts and ordinary UI scaling. Uses normal key input; the game's handler grades and reports the result. |
| Dalgona breathing | Uses the normal Q breathing input when the active fear bar rises, respecting the current breathing cooldown. It does not trace or complete the cookie. |
| Rope balance | Uses the normal A/D counter-input during the current Jump Rope balance prompt. Stops pressing after the indicator crosses the centre. It does not automatically jump the rope. |
| Red light brake | Optional movement brake when the current Red Light, Green Light traffic indicator is red. Default OFF. It is reactive to the client-visible signal and cannot guarantee survival or replace knowledge of the round. |
| Player outlines | Health colours, outlines only, optional usernames, OFF/OUTLINES/+NAMES. Removes dead and removed characters. |
| Glass outlines | Shows paired glass tiles when the current replicated break flag distinguishes the pair. CLEAR/AVOID labels are optional. Unclassified pairs receive no safety claim. |
| Camera | Extended zoom and optional FOV adjustment. FOV changes yield to scripted cameras/cutscenes. Owned camera changes are restored on unload. |
| Session | Current round, health, alive player count and the number of QTE inputs sent. This count is not a win counter. |
| Anti-idle | An optional client idle response. |

QTE, breathing, balance, outlines, extended zoom and anti-idle start enabled. FOV changes and the red light brake start disabled. Assistance pauses for focused text entry. QTE inputs also stop after local death.

## Teleports and unload

The universe guard is `7008097940`; this hub returns without initializing in other games. It installs no permanent autoexec file. When local file APIs and the executor's teleport queue work, the self-contained hub resumes in the next Ink place. Otherwise, execute the loader again after teleporting.

**Session → Unload hub** disconnects listeners, releases its own held keys, removes its overlays, releases the movement brake and restores its owned camera/cursor changes. A local stop marker prevents the queued copy from restarting after unload. Manually executing the loader starts it again.

The hub itself makes no HTTP requests after the initial loader and uploads no gameplay recordings. The separate collector remains available for further investigation:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/main/roblox-tools/ink-game-collector-v1.0.1.lua"))()
```

## Evidence and validation

This release uses the user's 4 December 2026 lobby/match capture and a separate read-only export of the current HBGQTE module. All 1,648 recorded bytecode programs reconstructed with matching lengths/checksums. The focused QTE export was also verified before offline inspection. No decompilation occurred during play.

The current HBGQTE accepts input after `Duration / 2.15` and expires around `Duration / 1.75`. The adapter reads the game's active prompt fields and uses the same clock. A GUI fallback derives duration from the native linear ring tween when a separate require cache is encountered. The hub does not replace the module's functions, fake result remotes or modify its grade.

```bash
python roblox-tools/ink-game-hub-v1/build.py
luau-compile roblox-tools/ink-game-hub-v1.0.0.lua >/dev/null
python roblox-tools/ink-game-hub-v1/tests/run_tests.py --luau /path/to/luau
```

Checks cover 120 QTE timing simulations across durations, frame rates and arrival offsets; overlapping keys; hidden/failed prompts; the GUI duration fallback; input down/up and native fallback; text focus and physical holds; full mocked hub/UI startup; Right Shift and cursor restoration; round transitions; camera cleanup; duplicate loading; unload/continuation; and the wrong-game guard.

**Live-match status:** this release has not yet been exercised in a real Mingle duel. Dalgona, rope balance and glass features are based on the captured current client implementations and also need their first live round check. Automated tests establish the implemented contract, not server acceptance, every game mode, future updates or an exemption from the game's rules. Server-only logic and unencountered content remain unavailable.
