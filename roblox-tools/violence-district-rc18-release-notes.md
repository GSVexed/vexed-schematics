# Violence District rc.18 — shield native readiness and HUD evidence (2 December 2026)

## Changes from rc.17

The zombie ESP now shows only explicitly awakened or genuinely moving zombies; rc.17 behavior is retained unchanged.

The native `ShieldSteer` module now timestamps each observed `RushVelocity` start and observes the game's existing `PlayerGui.ItemFrame.Gui.Bar` every ~0.7s during a rush without changing its appearance. It collects the bar's native size/visibility and timestamps any `RushResult`, `RushStop`, or `Charge` server signals. A maximum of three primitive remote-result values are recorded to keep logs bounded and avoid dumping arbitrary server data.

This lets the next shield-equipped match distinguish:
- The UI's **observed native progress** from an assumed ready time.
- The elapsed age of a rush when the server's result was received.
- Whether any early impact produces a server-accepted stun or carry drop, rather than only a local sound/animation.

## Do not confuse instrumentation with a charge-speed modification

The game description still says the shield must charge **at least 3 seconds** to stun. The captured client binaries contain a `STUN_READY_TIME` reference and UI functions `onStunReady` and `showStunIndicator`, but we have no authoritative evidence that a shorter client timer would shorten the server-accepted stun threshold. Therefore rc.18 **does not** change actual charge duration or artificially accelerate the native progress bar; that would visually promise stun readiness that might not exist and introduce ghost hits.

Only after an in-game shield receipt demonstrates a genuine shortened stun requirement should the native bar be synced to that proven time. The closer-to-pickup rescue concept is explicitly under investigation, not confirmed implemented.

All rc.16 manual steering/speed boosts, gun, auto pallet, parry, visual controls, zombie filter, camera, and anti-AFK remain retained. The rescue-ring overlay remains excluded.

## Quality gates

Official Luau compilation, shield source invariants, and exact preservation of every non-shield module in rc.17.
