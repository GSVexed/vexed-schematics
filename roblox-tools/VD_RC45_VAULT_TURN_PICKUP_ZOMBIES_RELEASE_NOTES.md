# Violence District Hub 2.0.0-rc.45

Improve fast vaults, Riot Shield turning and pickup awareness, and repair
active-zombie aura eligibility while keeping dormant map zombies hidden.

## Changes

- **Fast vault:** widen the eligible forward approach from 45 to 70 degrees,
  retaining real forward intent, native speed/blocked checks and physical
  Shift. Continue to request the game's native fastest tier without a run-up
  history requirement. Shift-up/native fallback behavior remains available.
  Record native tier attributes separately from a fast-tier request.
- **Shield turning:** smoothly increase manual correction from fine steering
  to 64 degrees/s normal or 72 degrees/s charged at large steering errors.
  The previous large-error rates were 32/36. Keep native heading, body,
  collision and velocity synchronized; retain current speed corrections.
- **Looking backward:** during the exact accepted native rush, map physical
  WASD to the shield's current direction before the native controller consumes
  it. A/D stay shield-left/right as the camera turns. Ordinary movement, focus,
  text entry, menus, ended/replaced controllers and native impact pauses do
  not receive remapped movement.
- **Pickup warning:** add a compact banner when a real killer begins its
  matching non-looping `killercarry` animation. Observe AnimationPlayed with
  bounded playing-track backfill. Do not wait for IsCarrying or a body weld.
  Display remaining animation time only when its actual playback data is
  valid; hide on stop, pause, death, despawn, lost range or disabled helper.
  The existing “Pickup alert + save guide” control owns both the warning and
  body guide. Rush and extra boost activation remain manual.
- **Activated zombies only:** allow sustained replicated locomotion to wake
  a real NPC even when its velocity/MoveDirection stay zero, including
  recognized anchored/scripted rigs. Support explicit lower-case state
  variants and AnimationController rigs. Generic Active=true alone is
  insufficient. Dormant/not-activated/dead states veto rendering. Isolated
  repositioning and in-place bobbing stay hidden. Activated zombies remain
  visible during idle pauses and reset on dormancy, death, despawn or round
  reset. Player ownership still overrides every NPC inference.
- Measure zombie range from the local survivor when available, so a distant
  intro/spectator camera does not erase nearby active zombies. Add at most
  three small hidden-filter observations per NPC for future diagnosis.

## Recorded match evidence

The user's completed rc.44 match was retrieved from the existing owned quiet
recorder, with checksums verified and zero dropped events/storage failures.
It contains 3,263 events over about 923 seconds. Zombie mode was ON, ten zombie
candidates were registered, zero were rendered and no awake transitions were
recorded. This identifies activation eligibility as a likely failure layer;
the old recorder did not include raw per-NPC activation flags or motion, so
the precise live cause is not claimed as established.

The same match recorded physical normal shield movement around 18.18 studs/s
against an 18.19 request after PreSimulation reconciliation. This supports a
local movement improvement in rc.44. It is not authoritative server-speed
proof or live validation of the new rc.45 controls.

## Skill-check frequency investigation

The examined desktop/mobile generator and healing clients receive their
checks through SkillCheckEvent.OnClientEvent and return results through the
corresponding SkillCheckResultEvent with the current challenge identity.
The random values located in the healing client choose goal Rotation;
generator random values include goal placement and special-check zones.
No client-owned base spawn-chance or frequency setting was found in the
examined programs. The authoritative server scheduling handler was not in
the captured client data, so server control is an inference from this boundary.
No frequency boost, fabricated challenge, replayed result or extra progress
is advertised or enabled. Existing auto skill checks continue to handle real
incoming challenges.

## Validation and scope

The pinned official Luau compiler/interpreter is
`97b2f4bf9cd935bed666f3e643a3b749b4d22f38`. The complete generated bundle passes
372 integration checks. New tests cover vault eligibility/fallback, backward
camera controls, bounded native turning, pickup onset/lifecycle and zombie
activation/exclusion. All four new families demonstrate named behavioral
failures against the exact published rc.44 baseline. The existing rc.44,
teammate-aura, combat, pallet, input/camera, timing and cleanup suites remain
part of the full gate.

Fixture behavior does not prove in-game rendering or server acceptance.
Fast-vault diagonal requests, pickup-cue timing, steering and activated-only
zombie rendering need current-match confirmation. No shortened server vault
duration, guaranteed save, early stun or four-second server burst is promised.
The native three-second shield stun cue and rear-angle flashlight exclusion
remain unchanged.

Publication and installation use the same immutable, checksum-pinned VD-only
loader flow. Update fresh joins only and retain the exact rc.44 rollback.
No live hub replacement, executor attach, PC configuration or unrelated
autoexec change is included in delivery.
