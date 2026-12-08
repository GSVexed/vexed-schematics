# Birmingham Hub 1.0.0-rc5

The driving helpers react more quickly and supply a modest increase in bounded forward force. Saved Volt, police Estate and other-car tuning stays intact; select Road or Pursuit to apply the updated presets.

| Change | rc4 | rc5 |
| --- | ---: | ---: |
| Base forward assistance, before strength/throttle/corner/slip factors | 3.6 studs/s² | 4.1 studs/s² |
| Launch-only assistance at rest, before strength/throttle | 2.2 studs/s² | 2.5 studs/s² |
| Braking assistance, before strength/brake input | 5 studs/s² | 5.8 studs/s² |
| Forward force ramp limit | 12 studs/s³ | 15 studs/s³ |
| New Road wheel target / steering response | +6% / 1.08× | +8% / 1.12× |
| New Pursuit wheel target / steering response | +10% / 1.12× | +12% / 1.16× |
| Target state updates | 5 Hz | Up to 10 Hz |

Launch assistance still fades out by 18 measured mph. The 12% configurable wheel-target ceiling, conservative lateral grip, native steering angles and collision/spin/airborne guards remain. An actual 78 mph native wheel target gives calculated targets of 84.24/87.36 mph with the new Road/Pursuit settings. These are requested wheel targets, not guaranteed measured speeds or server acceptance.

Same-wheel motor replacements now rebind correctly. Feature changes immediately clear old forces. The first driving exception releases assistance; existing fault handling remains. Removed minimap candidates are released. Settings saving verifies written bytes when read access is available. The menu has a saved 0.75–1.15× size slider, viewport fitting, drag cancellation on focus loss and clearer live driving state. Radar refresh is independent of the slower UI/camera update.

Preserved: per-car saved profiles, police and wanted-player finders, actual team colours, outline-only visuals, simple tags, minimap markers, camera zoom, anti-AFK, Right Shift, unload and other-game isolation. This release introduces no live collector or native diagnostic capture.

Validation: both bundles compile with official Luau 0.747. All 14 fixture processes pass, including 48 speed/frame-rate/preset combinations for acceleration/braking gates, saved tuning, motor replacement, transient contact error recovery, immediate toggling, 100-target pool pressure and cleanup. These tests cannot prove live physics, network acceptance or crash-free gameplay.

Rollback baseline: commit `9ae766f69ec2bb824acc75cbd9aeaa5671265cd8`, `roblox-tools/bvs-autoexec-v1.0.0-rc4.lua`, SHA256 `1fba1b684b799bd26cf50b718ee3ba38ddd7c882570dce048475c2303b30d88c`. Installation must verify the rc5 manifest bytes, back up the owned Birmingham entry and preserve unrelated loaders. No live-session replacement is needed.
