# Ink Game v3.2.1 — freeze-isolation candidate (not auto-executed)

**Scope:** experimental manual-load candidate on `fix/ink-game-freeze-isolation-20261205` only. The existing v3.2.0 stable release and user's disabled Ink-only Potassium autoexec are not changed. The user reports Ink Game is stable without the hub, which increases the likelihood of a hub-induced freeze but does not identify a specific module.

## First: remain without a hub for an independent control

Keep `%LOCALAPPDATA%\Potassium\autoexec\VexedInkGameHub.lua` absent. The previous verified loader was moved into a separate owned backup directory by the private PC runner. Do not auto-install this candidate.

## Controlled passive pilot (manual only)

In Ink Game after a clean Roblox restart, paste this **only when a controlled diagnostic trial is wanted**:

```lua
if game.GameId==7008097940 then getgenv().VEXED_INK_ISOLATE=true;loadstring(game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/fix/ink-game-freeze-isolation-20261205/roblox-tools/ink-game-hub-v3.2.1.lua"))() end
```

The passive pilot intentionally disables gameplay input, minigame automation, player/world overlays, auto-idle, camera changes, remote feedback subscriptions and teleport continuation, while keeping a small HUD, Right Shift/End controls, FPS sampling and the existing external diagnostics transport. It **does not claim to help win rounds**. The variable `VEXED_INK_ISOLATE` must be set to `true` before load; after a restart it does not carry over automatically. To return to an entirely clean baseline, fully close Roblox and do not execute any hub.

Only if passive mode is smooth should active features be considered for a separate staged experiment. Loading the same candidate without the flag enables normal behaviour, but that has not been live-verified and **must not be assumed freeze-free**.

## Specific fixes in the candidate

- Recognizes the explicit round name `Lobby` and the not-started match flag as idle; idles expensive checks, world index scanning, camera modification and world visuals until a real match begins. The old v3.2 logic considered only an empty round name plus `GameStarted=false` to be lobby.
- Supports explicit startup `state.isolation` mode to separate UI/recorder load from gameplay automation.
- Caps general world-index pumping to approximately 30 Hz during active matches, retaining high-frequency timing checks where needed.
- Applies an eight-second circuit-breaker for optional adapters that repeatedly exceed per-call budgets. Timing-critical input release, input ownership and context polling are excluded from the breaker.
- Preserves the independent PC recorder and the existing v3.2 settings architecture. No automatic executor filesystem writes have been added.

## Evidence and limits

The user's provided Medal video appears to show a sustained freeze around **18.5–18.8 seconds** into the clip, in the lobby. The independent recorder returned **no matching historical packets** at the queried time; its latest health indicated it was waiting for Roblox. Therefore there is no identified frozen Lua stack, and a single root cause cannot be asserted from the video. The clean no-hub comparison implicates the hub as a likely contributor.

Isolated CI validates:
- deterministic rebuild from modules;
- compilation with official Luau;
- all **25 regression checks** including new named-lobby and passive pilot cases.

**Validation run:** https://github.com/GSVexed/vexed-schematics/actions/runs/47528083264

Passing mock tests does not establish live Roblox/Potassium stability. Never automatically re-enable a hub during the no-hub control trial.
