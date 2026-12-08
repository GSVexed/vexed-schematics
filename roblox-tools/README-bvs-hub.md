# Birmingham Vehicle Simulator hub — 1.0.0-rc6

RC6 adds native-name handoff, police setup and target priority, clearer pursuit cues and driving corrections. See [RC6 release notes](bvs-hub/RELEASE-rc6.md). RC5 packages are retained as rollback. Saved schema-1 handling preferences and profiles remain compatible.

For Birmingham Vehicle Simulator place **136884392693398**, universe **10780119387**. Right Shift toggles the compact draggable menu. The hub provides bounded acceleration, launch and braking, improves steering presets, target updates and reliability, and adds saved menu sizing. See [the release notes](bvs-hub/RELEASE-rc6.md).

## Suggested profile

| Mode | Native wheel target | Illustrative value from a measured 78 mph baseline |
|---|---|---|
| Stock | Native | 78 mph |
| Road | +8% | ~84 mph |
| Pursuit | +12% | ~87 mph |

These are wheel-target multipliers, **not guaranteed real-world speed, replicated velocity, or another player's recording**. The game's minimap already reads measured velocity, which should change if the vehicle actually moves faster. An unchanged speedometer means the boost has not delivered additional actual speed. The HUD distinguishes actual, peak, and estimated wheel target.

The hub keeps independent **Chancellor Volt**, **Police Valkora Estate**, and other-car profiles. Settings migrate from earlier RCs. Both Road and Pursuit enable the native steering wrapper, bounded forward assistance, optional braking, conservative grip, and optional gentle launch assistance. A launch-only +2.5 studs/s² term is tapered by measured speed and fully disappears by roughly **18 mph**; steering, slipping, braking, reverse and spin conditions suppress it. The absolute in-game improvement is not verified.

## Handling stability

- **Curb recovery is removed**, not just turned off. Existing saved `curb=true` cannot re-enable it. The hub contains **no `ApplyImpulse` call**.
- Preserves the native **MinSteer** and **SteerDecay** values rather than increasing them, removing a potential source of abrupt turns.
- Lateral damping only works during a small, stable straight-line slip, and is capped at **2.2 studs/s²**. A stale force is cancelled immediately when lateral direction reverses.
- Forward force is cancelled immediately when throttle stops, reverse/neutral engages, or braking begins. Native reverse behaviour is preserved.
- Driving help pauses temporarily when vehicle yaw exceeds **0.9 rad/s**, lateral slip exceeds a threshold, a sharp motion change is observed, ground contact is lost, or the body tilts too far. It resumes after a **0.7-second** clean interval.
- BodyAngularVelocity wheel changes are constrained to supported driven wheels and forward throttle, with restoration on brakes, instability and exit. Native game overspeed handling remains active.
- The script does not assign AssemblyLinearVelocity or CFrame and does not guarantee server acceptance.

## Existing features preserved

Radar/minimap with native team colours, opposing-side and wanted filters, world outlines with no fill, labels, nearby police priority, POLICE indicators, a nearest-police finder, camera zoom unlocker (750-stud initial maximum), anti-AFK, saved configurations, unload/cleanup and Right Shift menu. Up to 24 highlighted world targets are retained to bound resource use.

## Installation and validation

The portable [hub source](bvs-hub-v1.0.0-rc6.lua) and [self-contained autoexec](bvs-autoexec-v1.0.0-rc6.lua) are available on this branch. The **autoexec is not silently installed** on the PC by pushing this repository commit; installing it requires copying the Birmingham-only file into Potassium's owned autoexec location. It checks both place and universe IDs.

```sh
python roblox-tools/bvs-hub/build.py
luau-compile --null roblox-tools/bvs-hub-v1.0.0-rc6.lua
luau-compile --null roblox-tools/bvs-autoexec-v1.0.0-rc6.lua
python roblox-tools/bvs-hub/tests/run_tests.py --luau /path/to/luau
```

The [Birmingham RC6 CI workflow](../.github/workflows/bvs-rc3-validate.yml) runs reproducible-build, compiler and mocked tests. These are **offline checks**, not proof of live physics, server replication or visually imperceptible modifications. Until a normal driving session confirms stable road performance, treat RC6 as a release candidate rather than a fully live-verified final.

