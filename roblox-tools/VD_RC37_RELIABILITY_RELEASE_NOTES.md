# Violence District Hub 2.0.0-rc.37 — Full-project audit reliability update

This new release builds on published rc.36 without changing its experimental native Riot Shield timings, Q pursuit, zombie wake policy, saved controls, character movement modifiers or server hitboxes. The review identified several unrelated reliability gaps.

## Delivered code fixes
1. **Held-RMB camera look no longer disables held-LMB auto pallet.** Native Aiming, TofAimZoom, active flashlight, override-look and action/focus restrictions still prevent interacting while an item has native ownership. A camera turn alone must not disarm the pallet. This is a client-side native-request fix; it cannot promise server stuns or immunity to damage.
2. **Flashlight preference can be enabled in lobby** before the item/network modules attach. This changes configuration readiness only; no lobby gameplay hook is installed.
3. **Parry now uses exact action-lease identity**, so an old attempt cannot release a different and newer parry's action owner.
4. **Teammate ESP emits bounded visibility transitions** with the reason an outline object was created or suppressed (role unresolved, distance limit, no anchor, explicit OFF, dead/escaped, character replacement, etc.). No player-name inventory or per-frame flood is added. An outline object existing is not proof the Roblox renderer displayed it.
5. **Overview describes assists as configured**, not incorrectly proven active.

## Source audit and remaining limitations

See [full 22-module audit](roblox-tools/VD_RC37_WHOLE_PROJECT_AUDIT_20261203.md) for every system, priority and follow-up.

- Actual server acceptance of 1.5-second charged Shield stun and 4-second burst remains **unverified**; prior captures saw server burst stops around 3.07 seconds.
- Twist of Fate gun hit receipts identify item feedback, not guaranteed target-specific saves. Flashlight and parry still need live outcome classification.
- The resurrected Q adaptive juke concept from a separate experiment is **not** in the current hub; Q is assigned to Riot Shield pursuit.
- Synchronous shield getgc heap acquisition is a *potential* performance hitch, not a confirmed source of any freeze.
- noFall writes captured native base movement values and needs evidence of perk interactions before changes.

This release is tested with official Luau compilation, native fixtures, full-hub integration, rollback and immutable release identity. All other-game autoexecs remain out of scope.

## Live follow-up

Rejoin VD to load rc.37; verify the version string. During chase, hold LMB near a valid pallet and orbit camera with RMB, then examine new diagnostics after a complete match. Track whether an accepted native drop, stun and damage occur independently. Observe teammate outlines for intermittent gaps and correlate new visibility reasons.
