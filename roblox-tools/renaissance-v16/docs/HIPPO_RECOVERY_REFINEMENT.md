# Hippo HUD and recovery refinement — 1 December 2026

## Result

16.5.1-rc1 repairs the charge gait display and makes recovery evidence distinguish native combat restrictions, actual progress and unverified multipliers. It preserves the 16.5.0 removal of stamina and endurance experiments and the existing hold-bite/minigame ownership rules. There are 27 registry entries and 31 source modules; no additional overlay or menu was added.

## Hippo HUD defect

The old painter captured the trot rim colour and cap alpha and applied those two properties to sprint/Burst. That captured colour could be inactive, Burst has its own orange colour, and the current skin uses a transparent Cap with a separate Plate. Native refresh also changes icon/ghost tint and animates UIScale. Restoring the first captured appearance could restore a stale gait after charge release.

The new presentation module uses the native UITheme palette and HudConfig skin values. It paints sprint yellow `(246,200,64)` and Burst orange `(255,140,60)`, preserves plate-based versus legacy cap styling, and uses the native 0.15-second colour transition and 0.22-second Back/Out pop. Stable frames skip redundant writes and animation restarts. Native HudTrot/HudSprint/HudBurst attributes are read, never published by the painter. Charge movement calculations and fatigue restrictions are unchanged.

On release, owned properties follow current native gait attributes. External replacement values are preserved. Owned tweens are cancelled; rebuilt GUI parts and unaudited builds stop painting. A presentation failure is contained by the Roblox bridge rather than stopping the hub.

## Recovery and combat findings

The captured NeedsConfig contains HEALTH_REGEN=0.01, HEALTH_REST_MULT=2 and HEALTH_NO_REGEN_IN_COMBAT=true. StatusConfig contains REST_MULT=4 independently for injury, bleed and venom. These are native Rest multipliers, not proof of a custom unconditional boost. The hub leaves these configured rates unchanged.

FeralSurvivalUI checks FeralCombatUntil against SafeTime before allowing its menu action. WolfController also uses this deadline for its menu path. This establishes a client eligibility check; the captured client does not establish the server's implementation or prove that editing this local attribute permits a real menu transition or combat healing. No server-accepted combat reset, always-heal-in-combat method, or menu bypass was established.

The hub continues requesting native Rest for an actual HP deficit outside combat and for a known condition where action policy permits it. Attacks, ability actions, feeding, capture, minigames, menus and protected movement transitions retain priority. Manual Rest retains ownership and its native pose. Automatic Rest renewals remain bounded and do not alternate false/true merely because progress is absent.

The refinement adds the actual remaining deadline to the recovery status, reads current configured Rest factors, observes manual Rest progress, and records combat HP changes in a separate bounded window. A combat HP increase is labelled with its source unverified; it does not become an automatic-recovery success or a verified multiplier. Damage, character/state changes and sampling gaps reset unsuitable windows. Unknown clock data excludes HP attribution while keeping independent condition recovery possible.

## Evidence provenance

Analysis used the already collected v2415 client programs offline, with the readable v2411 reconstruction as a cross-check for decompiler artifacts. No decompilation was performed inside Roblox and no captured native source is added to this public release.

| Current captured program | SHA-256 of decoded bytecode |
|---|---|
| FeralHUD | `13a300a4f3b9583b86da640a3fe1cf58a31fefb77b9792e65f27907da0474e64` |
| WolfController | `645d70ceb3d727d81b3c52e3a8b1534c321f2a5dc97d060666bf429503ff55dc` |
| FeralHippoClient | `65290350eb0d9cb373049d9b3a23fed4bd9a10ef26be8b276c9c381e241d2f12` |

## Validation

The official Luau compiler/interpreter at commit `97b2f4bf9cd935bed666f3e643a3b749b4d22f38` passes 252/252 client scenarios, including the previous 239. The added cases cover both skins, distinct sprint/Burst colours, current-gait restoration, external denial flashes, stable-frame writes, tween cancellation, HUD rebuilds and unsupported versions, isolated GUI failures, combat expiry/extension, separate combat HP evidence, manual Rest progress, changed native factors and an unavailable clock.

Packaging verifies every source module and protects the immutable 16.5.0 bundle/loader in addition to earlier rollbacks. The gate rejects hub writes to Health or FeralCombatUntil and direct Bite/BiteHit fabrication. Mocked checks establish those code properties; live combat healing, actual multiplier effectiveness and visual appearance still require game observations. Deployment receipts, when available, are recorded separately from these client tests.
