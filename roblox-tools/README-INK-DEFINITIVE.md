# VEXED / INK — Definitive gameplay hub

Updated: 6 December 2026. Scoped exclusively to Ink Game universe `7008097940`.
This is the complete maintained client-side project, not a guarantee of server victories
or a promise that every current mechanic can be automated.

**Release identity (immutable):**
- SAFE autoexec: `0d3af0cf2983d432da61204f24847bb692698973/roblox-tools/ink-game-autoexec-v4.1.0-safe.lua`
- Gameplay feature package: `2e5e7525e87d462315258ef784b185c6c844940b/roblox-tools/ink-game-hub-v4-features.lua`
- Autoexec SHA-256: `47def2f230e7473a9c45c73976037c4e251716ce00e12facc62f852cb4e185ea`
- [Luau CI verification](https://github.com/GSVexed/vexed-schematics/actions/runs/47621074130) — all 10 dedicated and 8 historical suites passed
- [Windows Potassium installation](https://github.com/GSVexed/chatgpt-minecraft-testlab/actions/runs/47621168798) — byte-verified, two other loaders unchanged

## Operational baseline

- Local SAFE autoexec built from `roblox-tools/ink-game-hub-v4/src/core.luau` opens the
  premium menu on Ink join; **Right Ctrl** toggles it, **End** unloads it.
  Roblox's Right Shift is deliberately ignored.
- SAFE mode has no frame/render listeners, input simulation, world scans, file I/O
  or startup network download. The user has confirmed that the prior SAFE v4.0.2
  ran without freezing; **the new active gameplay engine has not yet been
  proven freeze-free in a live match**.
- Clicking **ACTIVATE HELPERS** fetches only the immutable tested feature bundle
  and starts a single guarded Heartbeat scheduler. The menu pauses simulated
  game inputs until closed. **UNLOAD GAMEPLAY HELPERS** returns to SAFE.
- Context is polled at a slow lobby cadence and higher in a real match.
  Noncritical scans are capped, slow modules quarantined and visual work paused
  after frame stalls. Repeated severe stalls automatically unload gameplay
  without tearing down Roblox.
- The prior mouse-button anti-idle implementation was replaced by an optional
  VirtualUser idle gesture, avoiding indefinite held mouse-button leases.
  Camera settings are opt-in and restore owned values only.
- Client-memory settings, independently controlled feature switches, six menu
  sections, responsive side navigation, draggable window, dashboard, numeric
  tuning, high-visibility activation control and an optional compact match HUD.
- **Balanced** focuses on core input assists, **Full** adds bounded outline-only
  player and bridge visuals, and **Minimal** disables all automatic assistance.
  Experimental predictive rope jumping and Red Light braking stay OFF by default.

## Feature coverage

| Round | Implemented client-side behaviour | Evidence / limits |
| --- | --- | --- |
| Fighting / QTE | Reads latest native displayed key and ring; timed key pulses and local result tracking | Native mock timing regression, not a guaranteed server win |
| Dalgona | Tracks native cookie point geometry, guarded mouse tracing, fear-responsive breathing | Reworked Fear Bar accounted for; native progress required |
| Tug of War | Native circle/bar/rhythm checks and input ownership | Live strategy-vote benefit not fabricated |
| Lunchbox recovery | Server-clock visible check and outcome feedback | Only when timing data exposed |
| Pentathlon | Gonggi sequence/pieces, Flying Stone, Spinning Top and Jegi native cues | Multiple mechanics emulated; live recognition unproven |
| Ddakji | Native charge/power guidance | **Aiming/throwing remain manual**, not an auto-win |
| Jump Rope | Balance correction, optional predictive jump OFF | Physical collision outcomes are server-controlled |
| Red Light | Optional signal-driven movement input brake OFF | Does not assert elimination immunity |
| Glass Bridge | Break/Clear/Unknown/Modified evidence, next-row guidance | Only where replicated flags allow; no unsupported safe claim |
| Mingle | Headcount, distance/ETA and up-to-24 nearby feasible room estimates | No guarantee a door will stay open or room count won't change |
| Hide and Seek | Live streamed doors, native keys, exits, opponent-role outlines | Dynamically supports randomized maps instead of fixed routes |
| Combat / endings | Nearby hostile warning and native tool cooldown guidance | No invented hit success or server damage bypass |

## Appearance

A dark charcoal and mint **VEXED / INK** cockpit, soft outlines, six sections:
Overview, Assists, World Intel, System, Tuning, Diagnostics. A round-aware compact
HUD shows the relevant native cue while active. Player interiors remain transparent,
health/role colours replace heavy text boxes, and labels are compact.

## Test coverage

- Ten dedicated Luau suites: SAFE boot, full autoexec, UI/presets, end-to-end
  consent-based activation/unload, engine, Ddakji, loading cancellation,
  80-room/60-player Mingle, 6,000-widget lobby QTE and randomized Hide & Seek.
- Eight historical suites: input/release, QTE, Dalgona, Tug/recovery, Pentathlon,
  Mingle/HNS, Glass and outlines. Historical fixtures include **360 QTE timing
  cases**, **40 frame stalls**, **27 Spinning Top scenarios** and **329 cookie
  points**.
- The official Luau compiler checks both SAFE artifacts and the lazy gameplay
  bundle before CI publishes them. A passing mock does **not** establish actual
  server recognition, current client compatibility or immunity to freezing.

## Activation and diagnosis

1. Join Ink with Potassium attached. The SAFE menu opens automatically.
2. Click **BALANCED** in Overview, then **ACTIVATE HELPERS**, then close the
   menu with **Right Ctrl** to allow ordinary round input.
3. If a particular module causes stalls, press Right Ctrl and unload just
   gameplay helpers. Use Diagnostics > Copy only when a report is wanted.
4. Select **FULL** if bounded outlines are desired; increase distance/limits
   carefully in Tuning. Unverified Red Light and predictive Jump are separate,
   OFF by default.
5. **End** unloads the entire hub; full Roblox restart creates a clean
   hub-free comparison.

Only the Ink Game-owned Potassium autoexec file is replaced during release.
Every other game's loader and vehicle/combat scripts are outside this release.

## Update context

Ink Game was last observed updated on 4 December 2026. Independent event
tracking lists a 6 December Hide and Seek balancing update involving randomized
maps; this release intentionally scans current replicated map geometry instead
of hardcoding a route. The actual post-update client still needs live checking.
