# Violence District Hub 2.0.0-rc.29 — Lattice Compact UI

This release is a **UI-only design overhaul** built on rc.28. It retains the same combat assistance, Q evasion, shield, visuals, movement and diagnostics modules.

## What changed

- **Compact window by default: 650 x 485** instead of 830 x 650 (around 42% less window area).
- Slim **152px** navigation instead of 194px; a restrained 86px header and 44px footer.
- Replaced the oversized gold command-centre treatment with a low-contrast graphite/sage palette, quiet accents, short page titles, typography hierarchy, simplified navigation glyphs and tighter controls.
- All seven pages redesigned with shorter toggle rows, smaller control cards, compact metrics, slimmer sliders and dense, readable three-way ESP selectors.
- Shorter descriptions, less decorative UI, clearer native-vs-experimental status and smaller save/hotkey controls.
- Content scrolls only when the chosen size cannot fit the page. The window remains draggable and resizable. Right Shift still toggles the menu and RMB camera looking is preserved.
- **Schema 5 settings migration** converts the untouched rc.28 stock window to the new compact default, proportionally shrinks older custom window sizes once, and preserves every existing preference, including feature OFF states, colours, page, hotkey and other saved settings. Subsequent resizing is retained without repeated shrinking.
- Optimized rendering policy preserved: no blur, no new asset download and no per-frame layout reconstruction.

## Validation and safeguards

Official Luau compilation, all existing rc.28 runtime/shield/combat/evasion suites, enhanced compact-page and migration regressions, and full-bundle integration are required before release. 720p/1080p fixture previews are approximate layouts, **not real Roblox screenshots**.

**No new server-side advantage or hit-confirmation claim.** Experimental combat features remain marked TEST/WAIT. This release intentionally changes presentation and persisted window geometry only. The prior rc.28 checksum-verified autoexec remains the verified rollback. The installer must affect only `VexedViolenceDistrictHub.lua` for universe 6739698191 and leave FERAL/Jailbreak unrelated files untouched.
