# Walls v5.0.7 RC8 — bow accuracy correction

Scope: fix arrow drop being underestimated by the old constant 18% provisional gravity multiplier and 4.5%-of-range vertical limit; replace with a gradual bow-specific 48–76% gravity allowance and a bounded 23%-of-range vertical cap. The bow's on-screen predicted head lead receives a larger provisional ceiling (14% of viewport height, 70–155 px) without permitting unbounded skyward swings.

Calibration now only accepts candidate launched parts whose names and parent signal match the current projectile kind (arrow/bolt/dart vs spear), rejects unreasonable bow speeds/gravity, and stores schema 2. Earlier schema-1 bow/longbow/crossbow records are no longer trusted because they could be contaminated. Existing spear records remain supported.

A cosmetic muzzle more than 9 studs from the normal camera/character aim origin (18 studs when mounted) is ignored rather than contaminating bow prediction. Bow gravity fraction, launch-origin rejection and calibration state are observable through aim diagnostics.

All unlimited ESP, terrain safeguards, E ore finder, Backquote menu, sniper/gun and spear behaviours are preserved. Static CI checks cannot guarantee live bow hit accuracy; projectiles may have game-specific velocity changes, draw strength or dynamic parameters requiring measured in-game data. New candidate is not promoted until validation passes.
