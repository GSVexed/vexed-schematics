# Violence District Hub 2.0.0-rc.28 — Adaptive Evade

The primary addition is a survivor-only **hold Q** adaptive movement controller. It uses current threat position, recent motion, native Abysswalker attack evidence, the player's desired direction, and short character-sized obstacle/floor checks to rank arcs, sidesteps, reversals, full turns, mirrored fake-to-opposite-spin manoeuvres and simple escape routes. An eight-entry opponent-scoped history penalizes repeated left/right patterns and alternating feints. The movement direction is angular-rate-limited, and world-space intent is reprojected under your freely moving camera.

## Controls and safety

- Hold **Q** to authorize movement assistance; releasing it returns the native keyboard direction.
- Existing camera, sprint, jump, pallet, parry, crouch and shield behavior retain priority.
- No teleport, velocity, WalkSpeed, collision alteration, forced item use, remote spoofing, server hit assertion or full-frame world scan.
- Per-controller original method ownership restores safely. Unknown keyboard/controller, camera, missing threat, wall or floor data fail to native movement.
- The Movement page includes the toggle and a live experimental status label.
- Existing rc.27 shield, pallet, ESP, UI, settings and diagnostics are retained.

## Validation boundaries

The route scorer, anti-repetition history, smooth-steer bounds, mirrored feint/spin routes, ownership behavior and generated bundle are evaluated in official-Luau and deterministic fixtures. No live rank/casual test, server dodge acceptance, killer-specific win-rate claim, camera/ability timing comparison, or FPS gain is asserted. This prototype's source-derived native profile only recognizes the recorded Abysswalker Dark Severance cue; other killers use generic relative movement.

The previously validated **rc.27 loader remains available as rollback**. The SHA-256 loader verifies an immutable payload and refuses all non-Violence District universes. Fresh joins only.

## Follow-up acceptance

Review real hold-Q interactions in different corridors and in open ground, with and without W held. Prioritize instant manual restoration, no stuck keys, no unwanted direction flips, no pallet/parry interference and measured worst-case planning/geometry cost before promoting the feature beyond experimental.
