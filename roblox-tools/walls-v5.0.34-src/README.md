# Walls v5.0.34-rc35: Potassium Luau 200-register compatibility

**Verified root cause**: Potassium returned `Out of local registers ... exceeded limit 200` for RC32, RC33 and RC34, and then selected RC31. The existing CI used the upstream compiler and incorrectly treated those source files as runtime-compatible.

Release isolates all ESP/private local declarations behind a `do ... end` scope. It exposes only the 17 cross-module visual interfaces through the existing `U` namespace; other modules explicitly use those exports.

Changes preserve RC34 streaming resilience, player and mob fallback rings, RC33 strafe-aware aiming, RC32 corpse isolation and the RC31 removal of noclip. No gameplay mechanics or server remotes change.

Release gate: official Luau compile **and actual Potassium in-game `loadstring` compile-only** before promotion.
