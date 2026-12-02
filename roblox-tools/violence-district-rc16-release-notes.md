# Violence District Hub v2.0.0-rc.16 (20261202m)

**Status:** experimental local shield handling update. No claim of live server-accepted movement.

## Targeted changes relative to rc15

- One existing Assistance toggle renamed **Shield handling +**. It now controls both the already-tested-source steering bias and a minimal forward rush speed increase.
- **Normal rush:** request +4% horizontal velocity (capped at 18.2 studs/s); add up to **14°/s** of manual turning, versus rc15's 10°/s.
- **Charged rush:** request +3% horizontal velocity (capped at 23 studs/s); add up to **18°/s** of manual turning, versus rc15's 14°/s.
- No automatic aiming or activation, no stun range/duration change, no hitbox, animation, teleport, cooldown, item remotes or camera CFrame changes.
- Preserve only the native observed baseline for each controller output; when a previously boosted velocity is read back unchanged, **do not multiply it again**.
- When the feature is toggled OFF or unloaded, only restore native speed magnitude if the current vector still matches this module's last modification. Never overwrite a fresh native controller update.
- Continue logging baseline/requested/actual physical speed and steering correction during charging, to distinguish local changes from server-authoritative movement.

## Ground truth and limits

The retrieved private game client capture confirms the existence of \`ReplicatedStorage.Modules.Items.RiotShield.RiotShieldClient\` and the runtime \`RushVelocity\` \`LinearVelocity\`. The previous rc14 match archive did not include live rush events. No new ranked shield game was recorded for the update. The speed and turn figures above are client-side **requests/limits** and are not proof of a server-approved increased rush speed. If the server corrects the velocity, a user may see no improvement, jitter, or reduced stun consistency.

All pre-existing rc15 settings (including the saved on/off state for \`assist.shieldSteer\`) and modules remain intact. The old \`rc.15\` and \`rc.14\` scripts are retained, and the release should be reverted if live testing shows poorer handling or server disagreement.

## Validation gate

- Official Luau compiler on complete rc16 source.
- Source/regression invariants for universe scoping, existing gun/ESP/parry/pallet code, manual-only control and no remote calls.
- Offline speed noncompounding/caps and turn-rate checks.
- Hash-pinned Potassium automatic loader and Windows runner installation after validation.
