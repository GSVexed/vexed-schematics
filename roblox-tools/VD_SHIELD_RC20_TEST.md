# VD Riot Shield early-charge test — rc.20 (2026-12-02)

This is an **experimental test**, not a confirmed way to reduce the server's stun requirement. Built on the complete rc.18 hub without replacing your existing startup/autoexec.

## Load for a single test

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/vd-rc20-shield-charge-slider-20261202/roblox-tools/violence-district-hub-v2.0.0-rc.20.lua"))()
```

This loader intentionally targets a dedicated branch. It replaces the currently executing hub in the current VD client, but does not modify Potassium's installed autoexec file or the repository's main branch.

## Test instructions

1. Enter Violence District and equip Riot Shield.
2. Press Right Shift, choose Assist, and set **Shield stun-ready target** to **1.5 s** (enabled by default).
3. Start a normal manual shield rush.
4. Wait until the shield's native progress indicator reaches your selected value; press **H while still rushing**, aiming/contacting the killer normally. H submits **one** ordinary `Charge(character, sequence)` event, not a stun request. Ordinary secondary action inputs may still be subject to the game's 3-second captured local gate.
5. Watch **Shield** and **SERVER** status immediately below the slider. The first says when the experimental request was sent; the second requires actual server `RushStop("killerstun")` correlation before claiming early feedback.
6. If the killer gets stunned before three seconds, verify the carried survivor was released (and that the stun came from the shield, not a teammate). If the bar fills but nothing happens, that's **not** proof of an earlier stun.

## Why an H test input?

The native client closure snapshots the game's 3-second `STUN_READY_TIME` during controller startup. Patching the exported RiotShieldHitbox table alone may not change an already-running controller. A distinct **H** key during an active rush lets us send the normal shield Charge remote *early* under user control, once per rush. The server may reject or ignore it. It does not force server stun and is **not** a replacement for the default shield stun-contact mechanism.

The module also patches the client module table for future controller initialization and updates the **actual HumanoidRootPart BillboardGui Frame.element.UIGradient.Offset**, not the unrelated ItemFrame.Gui.Bar cooldown bar. The UI can be accelerated locally without any change to the server. It is intentionally labelled experimental in the hub.

## Evidence categories

- `shield.early-rush-request`: outgoing native Rush seen (typed/namecall-hook caveat).
- `shield.early-rush-accepted`: server says Rush accepted.
- `shield.early-manual-charge`: H pressed at or after configured time, local Charge call attempted.
- `shield.early-native-charge`: outbound native Charge seen when hook captures it.
- `shield.early-stop`: incoming server stop reason, same sequence, timing and early feedback candidate.
- `hub:GetReport().shieldCharge`: current status, settings, attempts and verified incoming early signals.

`RushStop("killerstun")` before 2.9 seconds after outgoing Rush with matching sequence is an early server-feedback candidate, **not** automatic proof of an interrupted rescue; confirm player pickup release separately. A callback received after three seconds could still reflect an earlier action because of latency.

## Reverting

Exit/rejoin to restore Potassium's existing configuration, or manually execute your previous rc.18 loader. No autoexec path or main-branch file was edited.

## Known limits

- Neither the local table patch nor H call demonstrates that the authoritative server's stun gate is adjustable.
- The native UIGradient can be concurrently tweened by game scripts; the patch writes it in render frames after the native UI is found.
- A selected 1.5 seconds is a desired *client request time*, not a guaranteed stun at 1.5 seconds.
- No live Roblox gameplay test or server acceptance proof has yet been performed.
