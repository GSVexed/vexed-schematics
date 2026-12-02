# Violence District v2.0.0-rc.17 — awakened zombies only

Scope: small Visuals-only follow-up to rc.16; all prior modules preserved.

## Problem

The current Zombie ESP classifies any recognised zombie model as visible, even when that model is a dormant, inert spawn. The user wants both outline aura and name tag hidden until a zombie is awakened and is able to move.

## Fix

- A zombie is **not eligible to render** until it has either:
  - a positive replicated awake/active state (attributes such as \`IsAwake\`, \`Awakened\`, \`ZombieActive\`, or \`State=Chasing\`); or
  - two consecutive real horizontal walking samples in the live match, with health, an unanchored root and a plausible speed.
- An explicit dormant/inactive/sleeping attribute or state suppresses its aura and name tag immediately and resets the motion-confirmation state.
- Once a zombie wakes, ordinary pauses/standing still do not hide it until explicit dormancy/death or model despawn. One-off placement/teleport jumps cannot independently activate an aura.
- The existing player ownership safeguard remains intact, so survivor teammates are not reclassified as zombie NPCs.
- Both outline aura and text tag use one shared gate. No new menu setting or large overlay; existing zombie OFF/OUTLINE/OUTLINE+TAG options remain unchanged.
- Zombie state transitions generate limited passive diagnostics without per-frame spam.
- Keeps all rc.16 Riot Shield, gun, pallet, parry, skill check and camera behaviour unchanged.

## Evidence, testing and limitation

Our older private match capture contained zero zombie NPC entities and did not reveal the zombie killer's exact state attribute, so no unsupported server-state claim is made. The positive-attribute list is a compatibility check; the conservative fallback is sustained root locomotion.

Expected behaviour: dormant stationary zombies disappear; moving/awakened zombies show normally; when an awakened zombie briefly stops, its aura stays. Exact in-match latency and state names remain subject to live validation.

The rc.17 build is checked with official Luau compilation and an isolated LuaU test harness using the actual extracted zombie filter, plus exact code-preservation checks against rc.16. The previous rc.16 is retained for rollback.
