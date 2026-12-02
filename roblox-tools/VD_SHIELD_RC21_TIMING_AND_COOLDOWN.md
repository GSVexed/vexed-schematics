# VD Riot Shield rc.21 — 3-second acceleration / 4-second burst / cooldown investigation
Status: **candidate build for manual testing**, not installed in Potassium autoexec. Based on rc.20 (and preserves prior rc.18 features).

## One-line loader

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/vd-rc21-shield-motion-20261202/roblox-tools/violence-district-hub-v2.0.0-rc.21.lua"))()
```

## Item statistics (known values versus client-side modifications)

| Field | Normal game baseline | rc.21 candidate | Verification limit |
|---|---:|---:|---|
| Initial normal rush speed | 10 studs/s | 10 studs/s before existing +4% steering assist | Native client + local request |
| Normal rush top speed | 17 studs/s (in-game description rounds to 18) | 17 studs/s plus existing +4% request (17.68 max on that profile) | Real movement can be server reconciled |
| **RAMP_TIME** | **4.0s** | **3.0s** | Module patch + constrained local velocity correction; server timing unknown |
| **CHARGE_SPEED** | 22 studs/s | 22 studs/s plus existing +3% request (22.66) | Existing rc18 feature |
| **CHARGE_TIME** | **3.0s** | **4.0s** | Native module patch + scoped live closure attempt; server may stop burst earlier |
| CHARGE_EASE_TIME | 0.5s | 0.5s | Unchanged |
| STUN_READY_TIME | 3.0s | 1.5s default slider target, 1.0–3.0s | Experimental server acceptance |
| ENDLAG_TIME | 1.5s | 1.5s | Unchanged |
| Maximum rush duration | 35s per item description | unchanged | Server-defined |
| **Normal listed cooldown** | **50s** | **50s (unchanged)** | Server-reported effective value is observed, not modified |

## What changed

- **Separate shield motion toggle:** Assistance tab > "Faster shield motion"; on by default; exact client target is 3.0s normal acceleration and 4.0s secondary burst. It is separate from "Faster Riot Shield readiness" and its 1.0–3.0s slider.
- **Native constants:** When available, changes `RiotShieldHitbox.RAMP_TIME` from 4 to 3 and `CHARGE_TIME` from 3 to 4. Reads back the local values. Restores owned changes when disabled/unloaded.
- **Existing native controller:** Attempts scoped source/signature-matched runtime closure patches; the module reports actual read-back count. Does not rewrite all functions containing 3 or 4 and never calls unrelated in-game remotes.
- **Local motion:** Existing manual steering module now requests speed progression toward `10 + 7 * clamp(elapsed/3, 0, 1)`, plus its usual 4% capped correction. This is local movement request, **not proof the server accepts the acceleration**.
- **Burst phase:** Still uses your normal game shield activation. The hub sends no artificial `Charge` request and does not add any hotkey.
- **Cooldown investigation:** Logs the second argument of genuine server `RushResult(accepted, cooldownValue, character, sequence)` on both accepted and denied rushes. A bounded 2s-sampled observer examines the **ItemFrame.Gui.Bar** recharge UI for up to 75s after receipt. The UI reports the raw value (units/meaning not asserted without observing it). The 50s base remains unchanged. The game may count from activation versus rush stop; receipts plus UI transitions help distinguish these.
- **Test outcomes:** Native `RushStop(reason, character, sequence)` and outgoing Charge are correlated; only real sub-3s `killerstun` with matched sequence is a candidate early stun. The fact a burst lasts 4s locally does not prove it did so server-side.

## Manual test

1. Load rc.21 only while in VD, equip the Riot Shield, and open Right Shift > Assist.
2. Confirm: stun target = 1.5s (experimental), faster shield motion = ON.
3. Use shield exactly normally. The desired normal speed ramp reaches top speed at 3 seconds; the optional secondary burst lasts 4 seconds **if the game accepts it**. No H key.
4. After one shield rush, inspect "Cooldown" under the shield controls for the incoming server value; the status is no longer an assumed constant.
5. For stronger proof, compare native rush ages and motion logs; test a full secondary burst and a real stun. The server might still enforce original speeds, charge duration and/or stun timing.

## Rollback

Return to the rc.20 test loader or previously installed rc.18. This branch does not modify main, Potassium autoexec, or other Roblox games.

## Notes for future work

The authoritative game server source was not present in the v11007 client capture. User-visible cooldown displays should not be accelerated unless authoritative availability is demonstrated. In particular, lowering a local `ItemFrame.Gui.Bar` value does not grant earlier use of the item. All new motion timings are candidate client changes, while **50 seconds is the documented base cooldown**, corroborated by the in-game description.
