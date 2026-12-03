# Violence District Hub rc.23 — Abysswalker-only Dark Severance auto-crouch + shield audit

**Release status:** source-tested candidate. No claim of guaranteed invulnerability or perfect live timing until a matched native crouch acknowledgement plus shield/health observation in a new match. All existing rc22 features retained.

## Summary

This release isolates **auto-crouch exclusively to the killer The Abysswalker**, and only when the captured **Dark Severance** animation `rbxassetid://100014992013740` plays. It does **not** crouch on normal attacks, other Abysswalker abilities or against other killers.

The original game description explicitly says Dark Severance is a horizontal slash dodgeable by crouching. The captured game-client records provide a native signature, not just a text/visual guess.

## Verified client-capture provenance

- Captured Abysswalker Dark Severance candidate animation began at client time **55.316s**; the killer's replicated `SlashHitAt` attribute changed at **56.110s**, ~**0.794s** after the animation started.
- The same animation appeared at **85.43s**; replicated `SlashPalletBreakAt` changed at **86.213s**, about **0.78s** after its start.
- Other activations appeared near **115.39s** and **143.84s**, consistent with a special-ability interval, but these did not produce a confirmed survivor hit in the recorded sample.
- Different animation asset `rbxassetid://75613723058031` accompanied `CorruptWindupAt` and is excluded from the auto-crouch trigger.
- `SlashHitAt` records the hit **at the attack**, and is therefore too late to use as the primary start trigger. This release only uses that attribute to avoid standing up immediately after an observed strike.
- The recordings **do not expose the precise last active damage frame**. The chosen release point is a conservative candidate, not measured perfection.

## Auto-crouch rules

The module is active only with all of these: user is in a round as a playable survivor, setting is ON, the actual *real player* killer's character has `MorphedKiller=="Abysswalker"`, the specific native animation is playing, there is a plausible threat based on distance and facing direction, the user has not already crouched manually, and a native keyboard-input backend is available.

- Normal anticipation: crouch when the **replicated animation reaches phase 0.24s** and the killer's heading/distance indicates a possible hit.
- Close range (within 13 studs): respond from **phase 0.08s** even if heading data is noisy.
- Candidate safe stand-up: **animation phase 1.24s** (about 0.45s after the recorded 0.79s hit), subject to a recent hit marker and interrupted-animation guard.
- The controller sends the game's existing default **C** keyboard input; it does not fake `Crouching` or `Crouchingserver`, override server damage, or forge remotes.
- Requires the real crouch state to acknowledge the request; a failed press times out rather than entering an input loop. Supports both hold-to-crouch and toggle-crouch cleanup. Manual crouches are never intentionally canceled.
- It automatically releases owned input on target change, morph change, menu focus loss, death or round change, respawn, disable or unload.
- Its event recorder includes the cue, phase, request, server crouch acknowledgement, release and damage events. No player identities or extra overlays are created.
- A rebound crouch key is currently unsupported; if the default C key has been remapped, leave this experimental feature OFF until input mapping is added.

## Riot Shield: first upgraded match (rc.21)

From the four verified server-acknowledged rushes in the ~756.1s match:

| Measure | Observation | Meaning |
|---|---|---|
| Rush requests and acknowledgements | 4 / 4 | The shield fired native requests and the server accepted them |
| Server `RushResult` cooldown | **50 on all 4** | Confirms original 50s shield cooldown reply; no cooldown reduction |
| `RushStop("killerstun")` | **2** | Two actual server-origin stun reasons |
| Stun receipts after rush starts | ~**4.72s** and ~**7.12s** | Does **not** validate a server-accepted 1.5s stun threshold |
| Local normal speed samples | ~13.95 studs/s at 1.76s; ~16.99 at 3.16s (rush #1) | Consistent with faster **3s** local speed ramp |
| Burst requests | 4 | Normal controls used; **4s** burst extension not proven |
| Scoped active closure patches | 1 stun guard, 2 ramp, 0 burst, 0 native UI-cue | Faster readiness is **still experimental**, while the burst timer was not verified in active closures |
| Recharge UI `ItemFrame.Gui.Bar.Size.X.Scale` | constant **1.73** over **148 samples** | Invalid indicator for recharge completion; corrected observer now rejects values outside [0,1] |

The rc23 shield module only fixes false progress telemetry. It preserves the existing 3s ramp and 4s burst **client-side targets**, manual shield controls and stun slider. It does not alter authoritative server cooldowns or claim genuine shorter stun eligibility.

## Manual validation (needed for a truly A-tier feature)

Use the rc23 one-line hub loader in a fresh Violence District session, then Right Shift > Assistance > "Auto-crouch: Abysswalker" (enabled by default). Against any non-Abysswalker killer: **zero automatic C input**. Against Abysswalker during Dark Severance: the hub should press C, see native crouch state, and release after the post-slash safety window. The native health/damage observation will tell us if a crouch was too early/late or whether the game blocked the action during an interaction.

Real acceptance must be measured in-game. Compiler and offline fixtures cannot guarantee every ping, animation override, ability interruption or animation variant. Never claim a guaranteed dodge merely because a C keypress occurred. In particular, the module uses the captured native animation ID, so it will fail safely if a subsequent update changes the animation.

## Installation safety

The rc23 code is on branch `vd-rc23-abysswalker-autocrouch-20261203`. It is scoped to Violence District's universe `6739698191`, preserves Right Shift toggle and all prior ESP/combat automation, and must use only the owned Potassium file `VexedViolenceDistrictHub.lua` with verified SHA-256 and a backup for autoexec. FERAL and Jailbreak autoexec remain untouched.
