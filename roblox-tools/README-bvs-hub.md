# Birmingham Vehicle Simulator hub — 1.0.0-rc1

First test build for **[NEW] Birmingham Vehicle Simulator**, place **136884392693398**, universe **10780119387**. It continues the completed 5 December capture and controller analysis. Its driving presets need live calibration; no server-accepted performance improvement has been measured.

Execute the versioned script once in Birmingham. **Right Shift** toggles the compact draggable menu. World outlines, enemy tags and the red/blue minimap layer start enabled. Driving starts with the **Stock** preset; choose **Road** or **Pursuit** in Drive to enable the driving features.

## Features

| Feature | Behavior |
|---|---|
| Responsive steering | Finds the tune table actually captured by the native `Steering` function. Adjusts steering increments by elapsed callback time and maintains a high-speed steering floor. Reports unavailable access or conflicting writers rather than claiming an unsupported change. |
| Acceleration and speed ceiling | A center-of-mass `VectorForce` supplies bounded forward acceleration while grounded, in forward gear and applying throttle. Acceleration tapers near the chosen ceiling and reduces during turning or lateral slip. Road defaults to 145 and Pursuit to 160 on the game's speed scale. The setting is bounded to 165. |
| Braking | Additional opposing longitudinal force follows the service-brake input, with reverse-gear behavior handled separately. It does not apply the parking brake. |
| Grip | Bounded lateral damping while grounded. It does not guarantee the absence of spinouts. |
| Low curb recovery | Optional, off by default in every preset. Requires sustained throttle with low progress, wheel contact, upright orientation, a short obstacle and clear space above. Uses a small impulse with a five-second cooldown. |
| Independent profiles | Separate Volt, police Estate and other-vehicle settings. Auto detection uses known model identifiers or the captured Volt tune signature. Select the police Estate explicitly if its spawned identifier is unavailable. It never borrows the civilian Estate's tune. |
| Minimap | Pooled red/blue dots use the native minimap camera, map divisor, rounded bounds and fade. Map rotation and zoom are read from that camera. Alignment still needs a live check. |
| Role policy | **Opposing sides** matches the requested blue allies/red opponents: police and paramedics form the emergency side; other teams form the public side. **Roles + wanted** separates medics and marks known wanted civilians as police targets. |
| World visuals | Outline-only highlights, with OFF / Outline / Outline + tag choices. Occupants share one car outline and marker; a known wanted passenger remains represented. A missing wanted value displays `W?`. |
| Pursuit cue | Nearest streamed opponent's direction, distance and relative closing/opening speed. This is a local position/velocity calculation. |
| Lifecycle | Only the actual driver's seat receives assistance. Exit, death, vehicle replacement and unload remove owned force objects and restore owned steering changes. Re-execution finds the existing local bridge even across executor environments. |
| Settings and Anti-AFK | Debounced settings in `VexedBVS/settings-v1.json` when the executor supports files. Optional Anti-AFK responds to the idle event. Missing capabilities leave accurate session-only/unavailable states. |

## Vehicle integration

The captured Volt controller caches horsepower curves, driven wheels, gearing factors and brake-force locals during startup. This build preserves those caches and adds a separate physical assistance layer. It does not change the speedometer to simulate an upgrade, relabel an FWD car as AWD, or treat a changed HUD value as a successful physics change.

The native accessory script's overspeed respawn request remains active. This release does not intercept remotes or disable that check. Its 165 maximum setting leaves a nominal margin below the captured threshold of `floor(speedStuds / 2.73) > 175`; collisions, falls, native acceleration or other forces can still affect actual speed.

Steering uses optional `getsenv` and `getupvalues`/`debug.getupvalues`. When those APIs are missing, radar and physical assistance can still operate, but native steering stays unchanged. Requiring the current car's tune is used only as a fallback for identifying its profile.

The Estate's actual moving behavior and exact spawned tune were not present in the earlier capture. Its profile stores settings independently and reads its live controller; no Volt numbers are substituted for its original tune.

## Validation

```sh
python roblox-tools/bvs-hub/build.py
luau-compile roblox-tools/bvs-hub-v1.0.0-rc1.lua >/dev/null
python roblox-tools/bvs-hub/tests/run_tests.py --luau /path/to/luau
```

The official Luau compiler accepts the bundled script and auto-execute export. Eight local suites check configuration validation, role/wanted classification, force gates, 30–240 Hz steering response, restoration with other writers, separate vehicle profiles, missing executor capabilities, save failures/recovery, partial-startup cleanup, duplicate launches, a 100-player mock, occupied-car consolidation, curb/wall discrimination, cooldowns and passenger-seat isolation. The auto-execute suite also checks early loading, wrong-game isolation and operation without a join-time download. These are code and mocked-lifecycle checks, not live physics or replication tests.

The source is modular under `bvs-hub/src`; the builder produces one standalone script and a SHA256 manifest. Runtime work uses cached rosters and bounded pools, with at most 24 world outlines, up to 128 sampled players, 5 Hz registry updates and a 30 Hz marker pass. There is no whole-world scan, bytecode capture, in-game decompilation, camera/FOV change or collector in the hub.

## First live check and continuation

Use the Volt normally, select Road, and compare acceleration, turning and braking with Stock on the same road. Check red/blue marker alignment while turning the camera. The Settings page can copy a compact status report containing profile/controller availability, assistance state, speed, contacts and error counters. It contains no player roster or chat and does not upload itself.

Use the police Estate's separate profile when it is next spawned. Live driving, visual alignment and observed replication remain the acceptance work. The existing capture had no useful high-speed segment and could not establish network ownership, so its analysis cannot certify those outcomes.

**Unload & restore vehicle** removes the hub. Re-execute after unloading to reset a subsystem paused by repeated errors.

## Automatic execution

`bvs-autoexec-v1.0.0-rc1.lua` contains the complete tested hub, preceded by an early game-loading wait. It checks both the current Birmingham universe and place before starting the hub, and needs no network download at join time. The scoped PC installer installs it as `%LOCALAPPDATA%\Potassium\autoexec\VexedBirminghamHub.lua` only when requested, verifying the pinned publication and installed SHA256. An existing owned Birmingham file is backed up before replacement. Other auto-execute files are preserved.

Executing the normal hub does not install files into auto-execute. The auto-execute file starts the hub with saved preferences; a fresh profile remains Stock until Road/Pursuit or individual assistance is selected.
