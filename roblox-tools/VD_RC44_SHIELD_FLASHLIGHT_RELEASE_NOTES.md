# Violence District Hub 2.0.0-rc.44

Riot Shield movement/pursuit and Magic flashlight improvements. Built on the
published rc.43 teammate-aura repair; its player visuals remain unchanged.

## Riot Shield

- Reconcile a fresh, accepted native RushVelocity magnitude in PreSimulation,
  after a native render overwrite. Preserve that renderer's horizontal
  direction and vertical velocity. Percentage requests never compound.
- Use observed physical movement for Left Alt pursuit prediction when
  available. A requested 18.19 studs/s is not treated as actual 18.19 movement.
- Track time since meaningful target position/velocity changes, reject motion
  discontinuities, reduce lead on reversals/stale updates, and account for
  bounded turn time. No abrupt character or camera facing changes.
- Estimate shield-width clearance with bounded, short swept sections and small
  alternate headings. Preserve native/manual movement and speed beside walls.
  A blocked route returns manual steering; native collision still owns stops.
- Prioritize previously verified native factories/closures immediately after
  acceptance instead of waiting behind an unfinished heap inspection. Bind
  startup tracks only after verifying both exact linked animation children.
- Estimate approach time from remaining acceleration, measured speed, target
  radial movement and turn time. Show pickup time remaining only from the
  actual linked carrier's matching playing animation and valid playback data.

Left Alt remains a physical hold during a manually started native rush. Release
returns WASD control. Rush and extra boost activation remain manual. The native
stun-ready cue remains **3.0 seconds**; earlier manual boost input is separate.
An ended rush, native impact pause, focus loss, menu, text entry, stale lease,
dead character or replaced constraint cannot receive a physics correction.

## Magic flashlight

- Acquire an eligible killer around the player, including outside the camera
  view, independently of the gun's pixel selection radius. Precise manual
  crosshair placement on the head is no longer required.
- Automatically direct the physical beam, native facing request and owned arm
  pose toward the current real target. Prefer its Head when the rig has one;
  explicitly record a rig fallback rather than silently scoring its torso as
  a verified head blind.
- Revalidate character, role, health, item ownership, fuel, distance and line
  of sight on every use. A cached target never bypasses a new obstruction.
  Other characters remain potential beam blockers.
- Exclude rear-angle targets using both the killer's replicated body and head
  facing, with a small frontal margin at the side boundary. Recheck this on
  every route, including a target that was cached moments before turning away.
  Missing/ambiguous facing data leaves the native beam unassisted.
- Respect manual activation, focus, text entry and menu state. Restore owned
  arm poses on cancellation. Record unconfirmed beams and observed blind-state
  changes separately; never manufacture a confirmed blind or personal save.

Wide acquisition changes the user's aiming requirement. Rear-angle assistance
is explicitly excluded. Wider accepted front/side blinds still depend on the
game's server; its blind cone/range and obstruction checks are unchanged.
The existing native fuel and activation behavior is preserved.

## Validation and limitations

The official Luau interpreter/compiler is pinned to
`97b2f4bf9cd935bed666f3e643a3b749b4d22f38`. The release gate runs the existing
combat, pallet, shield timing/stop, UI, camera/input, lifecycle, bootstrap and
teammate-aura suites, plus 41 new shield/startup/flashlight/guide scenarios.
The complete generated bundle passes 372 integration assertions, including
PreSimulation connection cleanup. All four new scenario families demonstrate
behavioral failures on the exact rc.43 source as a regression control.

The latest reviewed rc.42 capture had native requested speeds alternating
17/18.19 while physical speed plateaued around 16.4 studs/s, and did not bind
recognized startup tracks. These motivate the corrections; they do not prove
why the shortfall occurred. PreSimulation reconciliation and animation
rebinding still need current-client/live-match confirmation.

The owned historical client capture was integrity checked offline for the
flashlight review. FlashlightClient exposes manual activation/fuel, native
facing and arm/look updates. BeamClient exposes visuals. The authoritative
server blind-angle decision was not present in those replicated modules.
No new match capture or in-game decompilation was required.

No guaranteed early stun, four-second accepted boost, speed gain, shield save,
wider accepted blind or 100% self-unhook is claimed. Fixture success is not live
Roblox/server acceptance. Width sweeps and pickup/arrival timings are estimates.

Publication uses an immutable checksum-pinned payload and VD-only bootstrap.
Installation updates only future joins and retains the exact rc.43 rollback;
existing rc.42 artifacts remain preserved. No live client injection, attach,
restart, unrelated autoexec changes or PC configuration changes are included.
