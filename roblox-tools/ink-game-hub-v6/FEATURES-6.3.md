# Ink Hub 6.3.0 — all 26 feature settings

This inventory was checked against the maintained v6 source and exercised by the shipped-byte fixtures. Defaults below apply to a new settings file. Existing valid saved preferences take priority, including an intentional global pause. No feature setting was deleted or silently switched off for this release.

| # | Setting | New-client default | Implementation, dependencies and honest status |
| --- | --- | --- | --- |
| 1 | `qte` — Fight / QTE | ON | QTE + Sender; observes native button rings in non-RLGL rounds, estimates their timing and sends ordinary matching input. Tracks local pass/fail attributes; these are not independent server confirmation. |
| 2 | `cookie` — Dalgona Tracing | ON | Cookie + Sender + bounded Index; follows observed outline geometry with pointer ownership, native progress checks and stall limits. Trace exhaustion says “awaiting game result.” |
| 3 | `breathing` — Fear Recovery | ON | Assists + Cookie + Sender in Dalgona; reads the native fear UI and sends Q after its cooldown. Missing fear data is reported as unavailable. |
| 4 | `tug` — Tug of War | ON | Checks + Sender + GUI Index; circle/rhythm and compatible bar timing. Unknown layouts remain pending; input delivery is not called a win. |
| 5 | `recovery` — Lunchbox Recovery | ON | Checks + Sender when the recovery prompt is visible, across rounds; native start time, check ID, goal and server clock. Native result feedback is recorded separately. |
| 6 | `balance` — Jump Rope Balance | ON | Checks + Assists + Sender; reads native balance prompt, direction and cancellation feedback. |
| 7 | `pentathlon` — Pentathlon | ON | Checks + Sender + GUI/world indexes; Gonggi sequence and highlighted-piece input, Flying Stone bar timing, Spinning Top stabilization and Jegi trajectory/cooldown input. |
| 8 | `ddakjiGuide` — Ddakji Coach | ON | Checks GUI index; small native power-meter caption. Aim and throw remain manual. No success or optimal-power claim from an unknown meter. |
| 9 | `jump` — Auto Jump | OFF | Checks + Assists + Sender in Jump Rope; local rope motion prediction, grounded/zone/stun checks and jump cooldown. Experimental; predicted input is unverified. |
| 10 | `redlight` — Red Light Brake | OFF | Assists + Sender in RLGL; native traffic feedback/UI, reversible local WalkSpeed latch and one movement-clear call. Releases on green, focus/menu changes, respawn, disable and unload. Local braking cannot guarantee server acceptance or stop existing momentum. |
| 11 | `overlays` — World Outlines | OFF | Master for Visuals; outlines have transparent fill. Creates a bounded visual set only when relevant output is enabled. |
| 12 | `players` — Player Outlines | OFF (0) | OFF / OUTLINE / + NAME. Visuals + overlays; living contestant/optional guard filtering, health or HNS role colours, range/nearest-player limits. Selecting an active mode also enables the master. |
| 13 | `glass` — Glass Bridge Evidence | OFF (0) | OFF / OUTLINE / + LABEL. Glass + Index + Visuals + overlays; replicated break/clear/unknown evidence, pity/delayed-break modifiers and shatter feedback. Selecting an active mode enables the master. |
| 14 | `glassGuide` — Next Glass Panel | ON | Requires enabled Glass evidence and overlays. Uses grounded standing-row raycast and classified next row. Unknown or modified evidence remains unverified; no hidden safe-panel inference. |
| 15 | `mingle` — Mingle Guidance | ON | Navigation + bounded Index; observed room count/countdown, up to 24 nearby candidate rooms and cached contestant positions, including carried players. Occupancy and recommendations are estimates. World captions additionally require overlays. |
| 16 | `hns` — Hide & Seek Intel | ON | Navigation + bounded Index; live streamed door attributes, keys, exits and current role. HUD information works with overlays off; door outlines/labels require overlays. |
| 17 | `hnsFocus` — Role Target Filter | ALL (0) | ALL / OPPOSING. Filters player outlines during HNS using known hider/hunter roles; requires player outlines. |
| 18 | `guards` — Guard Outlines | OFF | Includes living guards in the enabled player-outline set. |
| 19 | `threats` — Threat Awareness | ON | Navigation in Lights Out, Dinner, HNS, Sky Squid, Squid Game and Rebel; nearest eligible hostile within 22 studs. Cooldowns are shown only with an available server-clock observation. |
| 20 | `hud` — Compact Match HUD | ON | Small current-round status while an engine is active and the menu is closed. Status distinguishes observed information from sent input. |
| 21 | `zoom` — Extended Camera Zoom | OFF | Engine camera task; opt-in maximum zoom of at least 512 in ordinary Custom camera mode, preserving cutscenes and restoring the owned prior value. |
| 22 | `fovEnabled` — Custom Field of View | OFF | Engine camera task; opt-in configured FOV in ordinary Custom camera mode. Restores only a value still owned by the hub, including replaced cameras. |
| 23 | `antiidle` — Idle Protection | OFF | One bounded VirtualUser idle gesture during an active engine, with focus/menu/text/QTE/cookie guards. No held mouse-button loop. |
| 24 | `roleColours` — HNS Role Colours | ON | Changes enabled HNS player outlines to hunter/hider colours. |
| 25 | `hnsNames` — HNS Minimal Names | ON | Adds short nearby names to enabled HNS player outlines, with a six-name cap and 180-stud limit. |
| 26 | `objectNames` — Objective Labels | ON | Enables native HNS door/exit captions when corresponding overlays are enabled. |

## Other preserved settings and controls

These are separate from the 26 feature rows: `autoRun=true`; overlay distance 700 (100–2000); requested player-outline limit 8 (4–24, effective engine cap 12 and reduced temporarily under frame stalls); breathing trigger 5% (2–20); FOV 85° (60–110); menu scale 0.76 (0.62–1.08).

Preferences retain the existing `VEXED_INK_PREFS_V5` schema and `VEXED_INK_SETTINGS_V5.json` path. File readback is required before the UI reports successful saving. Session memory remains available when executor file APIs fail.

The compact Quick view, searchable All Features view, collapsible groups, presets, size buttons, resize grip, drag, match HUD, diagnostic rows/copy, sampled incident evidence and End unload remain. Both Right Shift and the existing Right Ctrl toggle the menu. Replacing PlayerGui rebuilds the owned UI and disconnects its earlier input handlers.
