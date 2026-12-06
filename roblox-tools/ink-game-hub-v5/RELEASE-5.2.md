# VEXED / INK 5.2 — Reliability and performance overhaul

Release engineering date: 2026-12-06. Ink Game universe 7008097940 only.

## Primary motivation

The user confirmed that v5's staged lobby loader did not freeze, but v5.1
froze during Red Light, Green Light with the **Red Light Brake enabled**.
The recovered external on-disk trace contained only completed context
callbacks. Therefore no individual callback is proven to have caused the
freeze. The earlier high-priority ContextActionService input trap was a
plausible and avoidable risk.

This release focuses on preventing recurrence without hiding, dropping or
permanently disabling the user's selected features.

## Changes

1. **Red Light Brake rewrite.** No ContextActionService input sink, no
   interception of shift/Q, no 30 Hz repeated Humanoid Move call. Uses a
   reversible, ownership-checked local WalkSpeed stop at actual red/green
   transitions. The current speed and humanoid instance are restored only
   if the helper still owns the changed value. Native server movement and
   server recognition are not guaranteed by this client-side control.
2. **Round-specific task routing.** Red Light runs only signal observation,
   the explicitly enabled brake and optional player outlines; all
   Pentathlon, Mingle, Hide and Seek, Tug, Dalgona, Glass and QTE work
   is skipped in that round. Other rounds also only index active
   objectives and run their relevant helpers. No redundant Dalgona
   index pump or unnecessary visual folder allocation.
3. **Single bounded scheduler.** 30 Hz Red Light and 40 Hz other active
   rounds; no extra RenderStepped loop. Existing frame-stall recovery,
   severe-stall unload, short-term visual shedding and critical
   input-release protections remain.
4. **Adaptive backpressure.** Constant-time per-adapter timing/error
   profiles and temporary 0.5-second cooldowns for repeatedly slow
   critical helper callbacks. Settings are never overwritten.
5. **Streaming-safe indexing.** DescendantAdded callbacks only enqueue
   additions in O(1); user-defined matching and child traversal only
   run inside small time/work-bounded index steps. Avoids huge bursts of
   synchronous predicate calls during world streaming.
6. **Lower event and input overhead.** Remote traffic is dispatched only
   to currently relevant round handlers. Mouse-motion observation runs
   only during Dalgona/Pentathlon pointer assistance. Redundant held-key
   expiry checks are removed. Character-specific remote listeners are
   disconnected on respawn to avoid event handler accumulation.
7. **Split engine initialization.** Constructors are spaced over
   consecutive frames; a startup-in-progress guard prevents overlapping
   engine construction if the slow round monitor fires again.
8. **Safer crash diagnostics.** Every important begin/error is logged to
   an owned, bounded on-disk trace; normal completion markers are
   batched outside critical callbacks. Recorder prioritizes
   Red Light and active round adapters, not routine context calls.
   User-visible diagnostics now show the highest observed adapter
   cost and last actual adapter failure.
9. **Preserved user experience.** UI remains the smaller v5.1 compact
   quick view with search, all 26 feature toggles, and saved size.
   Right Ctrl opens/closes the menu. Auto mode and ON/OFF choices
   are persisted; there is no ACTIVATE button and no auto-disabling
   of features on subsequent joins.

## Verification

The official Luau compiler validates the self-contained autoexec and
all 13 smaller gameplay module files. Seven v5 automated suites cover
staged autojoin and preferences, compact UI, crash tracing, heavy streaming,
recovery, reversible brake transitions, and Red Light round stress including
1300 unrelated server effect packets. Eight older mechanic fixtures
cover minigames, pointer/input releases, navigation and visuals.

These are controlled simulations, not complete proofs of live game stability
or server recognition. A hard freeze can still originate from Roblox,
executor hooks or drivers outside the reach of Lua callbacks. The
user's next live Red Light test is needed before release health can
be confirmed.

## Deployment rules

Build from `roblox-tools/ink-game-hub-v5/build.py`. Pin all 13
staged modules to the **full immutable commit SHA** in
`src/COMPONENTS_COMMIT`, then run the compiler and tests again.
Only replace the checksum-verified Ink-owned Potassium autoexec. Preserve
every unrelated game's loader, existing Ink preferences and read-only
forensic evidence; never install an unvalidated build.
