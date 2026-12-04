# Violence District Hub 2.0.0-rc.48 — shield A/D directional consistency

This release is based on the published immutable rc.47 release. It targets only Riot Shield controls and retains the existing crouch timing, survivor ESP, awakened-zombie eligibility, pallet timing, vault assist, flashlight, parry, saved settings and diagnostic behavior.

## Fix
- **A is character-left and D is character-right**, including while the camera is behind or sideways to the player.
- During a matched, server-accepted native Riot Shield rush, physical A/D key state is stored separately from `Humanoid.MoveDirection`, then rebased onto the native heading on each turn. A camera-relative movement vector cannot reverse an explicitly held A/D key.
- Holding A+D cancels; releasing keys or a native server stop clears stale signed turn commands.
- W/S preserve forward/backward intent, and held Left Alt pursuit still owns target guidance until released.
- No remapping outside verified rushes, or during menus, focus loss, text entry, game-owned impact pauses, character swaps or round end.

## Verification
Official pinned Luau compiler, full inherited regressions, full-bundle lifecycle, signed manual-turn tests across four headings and inverted camera vectors, A/D cancellation/cleanup, immutable SHA-256 release identity and rollback protection. Release is permitted only if every gate passes.

## Limitations
Luau fixture validation does not demonstrate actual live Roblox movement or authoritative server acceptance. The server's existing shield stun requirement is not changed. The user's PC autoexec is updated independently using the existing private Windows runner, with checksum verification and an untouched rollback.
