# Birmingham Vehicle Simulator hub — 1.0.0-rc2

For **[NEW] Birmingham Vehicle Simulator**, place **136884392693398**, universe **10780119387**. Right Shift opens the compact draggable menu. This revision adds actual team colours, a police finder, zoom unlocking and modest relative driving presets.

| Preset | Top-speed target | Additional assistance |
|---|---|---|
| Stock | Native | Normal controller behavior |
| Road | Native wheel target +6% | Gentle acceleration, braking, grip and steering |
| Pursuit | Native wheel target +10% | Slightly stronger assistance |

For the user's reported 78 mph baseline, those targets are approximately **83 mph** and **86 mph**. The increase slider is limited to 12%. These are calculated targets, not verified road-test results. Each car retains its own profile and native reference; the police Estate does not borrow Volt drivetrain values.

## Visuals and police finding

- Outlines, name tags and map markers read **Team.TeamColor.Color**. Ally/enemy policy controls selection, separately from colour.
- Police have an independent OFF / Outline / Outline + tag setting, clear **POLICE** role labels and distance text. They receive priority over nearby civilian clutter when the local player is outside the police team.
- Police map markers are larger, carry a **P**, and have a light border for visibility. Names retain the actual team colour.
- A compact police finder gives the nearest available contact's bearing and distance. Missing streamed positions remain unknown. There is a separate police outline range, initially 6,000 studs.
- Characters on foot and occupied vehicles are supported. Occupants share one vehicle highlight and marker; a police passenger remains represented. Wanted information is preserved when available, with unknown wanted state shown where relevant to police work.
- Highlights live in an owned Workspace folder with explicit Adornee references. Their fill stays transparent. Billboard labels live in PlayerGui and are removed on unload.
- The map overlay uses the native camera, map divisor, rounded clipping and fade. Available map contacts are independent of world-outline range; it does not invent positions for unstreamed players.

## Zoom

The **Camera** tab contains the enabled-by-default zoom unlocker and a 100–1,500 stud maximum-distance slider, initially 750. It opens the normal mouse-wheel range and reapplies it after native vehicle zoom resets. Scripted cameras suspend this override. Disabling or unloading restores the latest observed game limits. Camera transforms, subject, type and FOV remain under the game's control.

## Driving changes

The previous build added a force but left the native wheel velocity target unchanged. The captured Volt controller assigns **103.4 rad/s** before applying wheel commands. A BodyAngularVelocity motor actively maintains its target, making that a relevant constraint to investigate when the reported actual speed remains around 78 mph. This is a code-based explanation; the attempted live inspection did not return a usable receipt.

This revision adjusts the existing supported driven-wheel commands by the selected small percentage while preserving the native driven-wheel layout, brake commands and reverse behavior. It ramps the adjustment and a small center-of-mass force. Braking and lateral damping are also reduced and ramped. It does not assign vehicle velocity, teleport the car, change the speedometer, relabel FWD as AWD or replace cached horsepower curves.

The driving card separates **actual mph**, **measured peak** and **calculated target**. The original minimap reads character AssemblyLinearVelocity magnitude divided by 2.73, so its 78 mph reading is measured client movement rather than a capped display. A target cannot certify server-visible speed or the appearance in another player's recording.

Curb recovery remains optional, with a five-second cooldown. All presets start with it off; migration from rc1 disables a previously saved curb setting. The native overspeed respawn check remains active. Assistance pauses outside the actual driver's seat, while typing/unfocused, with parking brake/engine restrictions, and without sufficient wheel contact. Unsupported wheel controllers expose an unavailable target rather than an invented top-speed gain.

## Settings, lifecycle and execution

Separate Volt, police Estate and other-vehicle settings persist in `VexedBVS/settings-v1.json` when supported. Saved rc1 driving options migrate to the gentler settings without retaining the old 145/160 targets. Anti-AFK remains configurable. Exit, vehicle replacement and unload clean up owned force objects and restore owned motor, steering and zoom changes. Duplicate execution reuses the running instance; a new version unloads the old one first.

`bvs-autoexec-v1.0.0-rc2.lua` contains the complete hub and needs no join-time download. It waits for game loading, then checks both Birmingham IDs. The scoped installer writes only `%LOCALAPPDATA%\Potassium\autoexec\VexedBirminghamHub.lua`, with an owned-file backup and SHA256 verification. Other auto-execute files are preserved.

## Validation and remaining checks

```sh
python roblox-tools/bvs-hub/build.py
luau-compile roblox-tools/bvs-hub-v1.0.0-rc2.lua >/dev/null
luau-compile roblox-tools/bvs-autoexec-v1.0.0-rc2.lua >/dev/null
python roblox-tools/bvs-hub/tests/run_tests.py --luau /path/to/luau
```

Twelve local suites cover the original lifecycle and force gates, 30–240 Hz steering, team-colour equality, distant police priority, P markers, team changes, zoom restoration, scripted-camera suspension, motor target ramping/restoration, preserved braking/reverse behavior, 100-player pool bounds and rc1 upgrades. Both release artifacts compile with official Luau. These are code/mocked-lifecycle checks; live handling, map alignment and replication still need normal driving validation.

Work remains bounded to cached rosters and pools: at most 24 world highlights, up to 128 sampled players, 5 Hz state updates and a 30 Hz marker pass. There is no whole-world scan, bytecode collection or in-game decompilation. The compact status report includes measured peak, native wheel reference, calculated target, motor adjustments, police contacts, zoom state and error counters.
