# Violence District — seamless shield readiness candidate rc.20

**Build:** vd-rc20-shield-charge-slider-20261202 | **Default selected target:** 1.5 seconds | **Control method:** original shield controls ONLY. No H key, no automatic Charge request and no extra on-screen test bar.

## Try the candidate

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/vd-rc20-shield-charge-slider-20261202/roblox-tools/violence-district-hub-v2.0.0-rc.20.lua"))()
```

1. Enter VD, equip Riot Shield, open **Right Shift -> Assist**.
2. **Faster Riot Shield readiness** is enabled by default; adjust **Shield stun-ready target** using the 1.0–3.0 s slider (default **1.5s**).
3. Close the menu. Use and steer Riot Shield exactly as you usually would, including normal contact with the killer. **No extra keyboard input is required.**
4. The hub changes the replicated client `RiotShieldHitbox.STUN_READY_TIME` value and attempts to find the already active `RiotShieldClient`'s *specific live stun eligibility closures*. The game's own shield-readiness billboard gradient is accelerated from 0.95 to 0.05 on the selected timer, not the item-recharge bar.
5. The Assistance menu displays whether a live client gate patch was found, and whether an early server `RushStop("killerstun", character, sequence)` was observed. Only the server-authoritative response and an observed carry release can establish a real shortened save.

### Current limitations

The **3-second value is present in the native client**. The shorter client setting, and even a live-closure readback, **do not prove the server permits earlier stuns**. A normal shield contact may still follow a 3-second server rule. No live early-stun test has been performed.

The module patches **only** RiotShieldClient-scoped functions whose constants match a conservative time/remote guard signature (or a UI cue signature) and have one unambiguous numeric 3-second upvalue. A game update or different Potassium introspection implementation may prevent this. The status will display `NOT CONFIRMED` rather than misleadingly reporting a guaranteed shortened stun. Any set of ambiguous upvalues is left unchanged.

- Original shield movement and control bindings preserved.
- No synthetic outgoing `Charge`, `Rush`, or stun request is issued by the shield slider.
- One selected timer per native attempt; existing rushes are not supposed to update mid-way.
- Client module and upvalue patches are restored on unload when still owned by this hub.
- Hub's current rc18-based features preserved; Potassium autoexec and the main branch **not changed**.

### Revert

Rejoin to allow your existing Potassium configuration to load, or re-execute your previous rc18 loader. No persistent startup modification was made.

### Distinguishing signal vs actual stun

An early incoming `RushStop` reason `killerstun` with the correct sequence before 2.9 seconds after outgoing `Rush` is strong **early feedback**. To count as a pickup save, the appropriate killer must be stunned and the relevant carried survivor must actually be released. A filled UI bar by itself proves nothing about server eligibility.
