# Ink runtime rebuild — 6.0.0

This rebuild addresses recurring Roblox hangs across the hub's shared runtime.
The latest recovered report confirms a hang after engine startup; it does not
identify a proven failing feature. Existing minigame mechanics remain available.

## Changes

- A separate runtime admits one gameplay worker at a time. If a native or
  executor call yields, incoming frames are counted and discarded instead of
  creating an expanding backlog of overlapping callbacks. Waiting work is
  measured, and ordinary completion resumes scheduling automatically.
- Heartbeat requests work; the gameplay pipeline runs in a scheduled worker.
  Unhandled cycle errors have bounded retry delays. Slow optional work is
  postponed, while unrelated graphics frame stalls no longer permanently
  disable all selected features.
- Active-round diagnostic checkpoints never call executor file APIs. Sanitized
  section and sampled native-input boundaries go to the existing independent
  Windows recorder through its validated console envelope. In-memory traces
  are bounded; local trace and fault files flush in the lobby or on clean unload.
  Preference changes remain debounced and explicitly verified by reading the
  written bytes back. The file writer allows one outstanding operation and
  backs off after an error.
- Native input is checked again after returning. A mouse/key down that returns
  after pause, focus loss or unload is tracked and released immediately.
  Failed releases retry without depending on a live engine connection.
- The Red Light brake retains the original movement value until restoration
  succeeds. Transient restoration failures retry with delays, including after
  unload. Recorder failures cannot lock input dispatch. New native movement values retain ownership. Focus loss remains
  paused until focus actually returns.
- Streaming indexes remove stale objects in constant time and keep their
  ordered results bounded by their configured capacity, even during continuous
  creation/removal. They no longer depend on the world becoming quiet before
  reclaiming old result entries.
- Startup checks cancellation between staged constructors. Pause and unload
  invalidate pending startup; late HTTP results cannot compile modules after
  unload. Round cleanup resets QTE and traffic-light state. Server-time sampling
  occurs only while its recovery prompt is visible, and unrelated rounds no
  longer run the recovery adapter continuously.
- All 26 feature controls and the compact searchable, draggable, resizable UI
  remain. Right Ctrl toggles the menu; End unloads. Auto mode needs no activation
  button. Existing V5 preferences and filenames are retained for compatibility.
  Newer session choices take precedence over an older disk save after a failed
  write. Unload flushes outstanding preference changes.

## Verification

The release contains one self-contained bootstrap and 14 independently compiled
components. All components are pinned to the full immutable commit in
`src/COMPONENTS_COMMIT`.

```sh
python3 roblox-tools/ink-game-hub-v6/build.py
python3 roblox-tools/ink-game-hub-v6/tests/run_tests.py --luau /path/to/luau
python3 roblox-tools/ink-game-hub-v6/tests/compat_tests.py --luau /path/to/luau
```

The 17 runtime suites include a suspended native call receiving 200 frame
requests, the real engine receiving 120 Heartbeat events during a suspended
brake call, 108 transitions across nine round types, 2,000 object churn cycles,
1,300 unrelated effect packets, zero diagnostic file writes during live round
startup and 25 brake transitions, constructor cancellation, late HTTP/input
completion, failed releases, focus loss, preference readback and immediate
unload. Eight mechanic suites use the exact source selection shipped by V6 and
cover QTE timing, cookie tracing, Tug/recovery, Pentathlon, navigation, bridge
classification, visuals and input ownership.

The companion's Windows tests validate V6 boundaries without a settings
handshake, clean-unload recording limits, atomic saving and existing redaction
and post-exit reporting behavior. The installer verifies the pinned bootstrap's
exact SHA256, backs up the owned Ink loader and checks other autoexec files.

These controlled tests do not establish that the reported live hang has been
eliminated. A native call that blocks the whole Roblox/executor process remains
outside the recovery powers of Lua. Recorder boundaries identify observed
activity and incomplete operations; they do not alone prove crash causality.
