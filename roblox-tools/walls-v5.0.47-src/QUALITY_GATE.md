# Walls RC48 — own VIP wolf never hostile

## User-reported regression
The user's summoned/ridden wolf received the ordinary wolf outline and triggered the aiming helper. RC47's owner filter read OwnerUserId/OwnerName and occupied Seat, but some native mount rigs have neither on the rendered Wolf model, and third-person `mountedAimContext` excludes the mount only when it succeeds in resolving the nested rider model.

## RC48 treatment
- Confirm local ownership by native owner/rider attributes, ObjectValue links, local Humanoid seat, local-rider weld/assembly, native camera subject, or an explicit mount ID; a seatless custom ride needs a native riding flag AND rider-over-wolf geometry.
- Never infer ownership solely from a nearby wolf, so wild wolves remain eligible.
- Remember the exact identified live mount Instance and named mount wrappers; remove from world highlights and combat caches when ownership becomes known.
- Exclude from registry ESP repair, cached/new target discovery and final aim-lock candidate validation, even if previously registered.
- Retain RC47 independence of hostile animal ESP from Z world-object toggle, preserve ore, UI keybinds and freecam.

## Gate
Official Luau compile; six thousand existing mixed feature tests; actual extracted ownership function testing with mocked Roblox Instances covering own mount metadata, seat, ObjectValue, weld and wild unowned wolf nearby; no runtime crashes or false wild wolf suppression. RC47 remains staged and RC46 immutable rollback until verified live.
