# Violence District v2.0.0-rc.19 — visible early-charge **test** bar

Date: 2 December 2026. Experimental visual cue for faster shield-hit testing.

## Why

The previous rc18 had quiet timestamps/receipts and the full native three-second timing, but gave no simple on-screen cue for intentionally testing a hit sooner than three seconds. The user explicitly requested that the shield UI visibly progress faster during the experiment.

## Implementation

- Adds a small, non-interactive **Shield test bar** UI anchored beside the live native \`ItemFrame.Gui.Bar\` when available, otherwise at the lower centre of the screen. It appears **only during a genuine observed native \`RushVelocity\`**, not in the lobby, and disappears at rush end.
- The **amber bar fills over 1.5 seconds**, then shows **EARLY HIT TEST - TRY NOW**. It is explicitly marked **NOT VERIFIED / TEST ONLY**, because this is an experimental *attempt timing cue* rather than proof the server will stun.
- Once the same rush reaches **3.0 seconds**, it changes to a green **NORMAL CHARGE ~3.0s** reference. This is the game's published stun-time reference, still subject to server conditions.
- It does **not** accelerate or obscure the game's actual bar; it is a compact adjacent visual. The game's item GUI may represent cooldown or a different phase, so overwriting it is inappropriate without observation.
- Independent default-ON toggle **Shield test bar** in the Assistance movement row; existing **Shield steer** toggle still controls rc16's limited +3%/+4% speed and turning. The separate rescue circle remains shelved.
- The bar is anchored from native UI coordinates when recognised; otherwise a lower-middle fallback keeps it visible.
- Uses a 20-Hz throttled UI update, cleans up on rush end/unload, and logs a single transition event per stage. No per-frame server calls, automatic item activation, target acquisition, screen tracking of opponents or HUD edits outside the shield.
- Zombie-awakening ESP from rc17, server-receipt and native bar observations from rc18, existing gun/parry/pallet/camera etc. remain unchanged.

## Crucial limitation

This is a **visible experimental cue only**. rc19 does not change \`STUN_READY_TIME\` in native game code or any server-side stun rule. The game may reject 1.5-second hits; that is the point of capturing a test. If a hit before three seconds produces only local sounds/animation without a server-confirmed stun/carry-drop, do not call it successful. We will not label the early marker as genuinely ready until the evidence supports that conclusion.

## Validation

Official Luau source compile, exact preservation of existing modules and controls except the new UI/toggle, LuaU stage testing at 0s/0.75s/1.5s/2.99s/3.0s, no native bar assignment, and checksum-verified game-specific autoexec.
