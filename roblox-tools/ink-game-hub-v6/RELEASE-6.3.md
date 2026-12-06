# Ink Hub 6.3.0 — lifecycle and passive-recorder release

The 6.2.0 RLGL session also hung on 6 December 2026. This release corrects reproducible source defects and limits background diagnostic activity. It has not been proven crash-free in a full live match. No new match or native crash capture was requested during development.

## Confirmed findings and changes

- **Source/release divergence:** the normal builder still emitted 6.1.0, while playable 6.2.0 was patched separately and forcibly enabled autoRun. All 14 v6 modules now have maintained v6 source, one reproducible 6.3.0 build, byte manifest and mandatory immutable-pin verification. Saved pauses are respected. CI no longer rewrites the development branch after validation.
- **Input dependency failure:** lazy consumers could be constructed against a placeholder if Sender initialization failed. Consumers now wait for the real dependency; constructor failures back off and recover without changing preferences.
- **Late constructors:** a queued or yielding constructor could publish after its round, character or settings changed. Pre/post validation and lifecycle generations now reject it and destroy the returned object. Initial context construction is checked again before attaching listeners.
- **Round ownership:** 6.2.0 cleared many indexes but kept constructed adapters and other round state. Unneeded adapters are now destroyed in reverse dependency order on round/character changes and when their features are disabled. Pending feedback and failure state are round-owned.
- **Focus and input:** late Sender construction retains the current focus/menu state. Its permission check revalidates native round, character and feature ownership before input. Releasing an owner clears its reservations. Existing failed-release retries remain bounded and survive unload.
- **Effect callbacks:** adapters previously ran directly inside replicated event handlers. Handlers now retain only known fields in a fixed-key coalescing mailbox; the single worker processes them. Replacement shared/character remotes are reconciled periodically and old listeners are disconnected.
- **Streaming/unload:** index queues have a strict 4096-entry bound, old-generation callbacks cannot mutate new roots, and destroyed indexes/QTE/cookie adapters cannot restart. Existing per-pass item/time budgets and capacity limits remain.
- **Minigame correctness:** cookie progress handles Done points that stay in the outline and nested indexed points. Missing fear is unknown, rather than a fabricated zero. Spectator/guard assistance is gated. Ddakji captions describe observed meter data and manual input. Prior-camera FOV is restored when the camera is replaced.
- **UI:** all 26 settings remain; round-adapter diagnostics, replacement-PlayerGui recovery, current viewport sizing and Right Shift support were added without more tabs.
- **Recorder:** the audited Windows agent had an unarmed memory-threshold MiniDump path, default Potassium polling and a possible zero startup memory baseline. The companion change removes that dump path, disables bridge polling and native captures by default, refreshes process samples, preserves unknown thread counts and persists zero-telemetry process reports. Explicit native diagnostics remain separate opt-in operations. No raw dump or token is exported. A separate 1 Hz task emits a bounded sampled activity packet with component pin, round, last operation, worker age and any raised Lua traceback. It does not run transport inside gameplay callbacks and stops itself if transport takes over 50 ms. This adds sampled evidence, not an instruction trace. A private scheduled pickup exports sanitized incidents approximately every 15 minutes; an hourly condition watch retrieves new reports for analysis. Scheduling requires the Windows runner to be online and may be delayed by GitHub. No running client is injected or paused.

## Evidence from the reported crash

Existing Windows records were retrieved without injecting into Roblox. The session ended around 11:37:45 UTC, with application-hang event 1002. The recorder reported a peak working set around 4096 MB, no valid Lua boundary packets, no armed native capture and a failed legacy automatic minidump attempt. CPU/thread samples were unusable and the startup baseline was zero. These records confirm the hang; they do not establish a memory leak, anti-cheat cause, offending Lua function or native thread. The companion recorder fixes address these measurement and interference risks without claiming they caused the hang.

## Offline verification

The release suite runs 22 lifecycle/runtime fixtures, eight existing minigame suites, the playable-release fixture and the historical tiered-isolation regression (32 fixture processes). Coverage includes constructor failure/recovery and cancellation, queued work after unload, focus/manual takeover, settings round-trip, stalled native calls, brake restoration, GUI/remote replacement, streaming churn and cleanup.

The extended-session fixture runs 216,000 frames across 360 round visits, 20 respawns and repeated focus/menu changes: 120.8 simulated minutes, at most one worker, 7,554 tree snapshots and zero retained tracked listeners or scheduled callbacks after unload. The event fixture coalesces 25,000 effects and replaces remote sets 100 times. Existing mechanic suites include 360 QTE timing cases, 40 frame-stall cases, 329 emulated cookie points and 27 Spinning Top control scenarios.

These are mocked Luau results, not a two-hour Roblox soak or native CPU/memory benchmark. Full game GUI, physics, network timing, executor and server behavior remain external limitations. Input helpers cannot guarantee server acceptance, and unknown glass/room/role data remains unknown or estimated. HTTP/executor operations cannot be preempted by Luau; yielding results are rejected once control returns.

## Reproduce and rollback

Run `python3 roblox-tools/ink-game-hub-v6/build.py`, compile both 6.3.0 bootstraps and all 14 modules with the pinned official Luau CLI, then run the four test runners in the runtime workflow. `tests/verify_release.py` compares all pinned module bytes and all manifest hashes. The final release commit and CI run are recorded in the delivery receipt.

Rollback remains the exact 6.2.0 bootstrap at commit `76469978b88180df24085fd68e1b16a0ae5f6326`, SHA-256 `b667388c87921c24407be43db8a30753d6e242174ba7b47ace944973ae8caa31`, with components at `1b601911e91f730a9655c674e75b5dcf4a1f2fbe`. It is a recovery option, not a stability recommendation: that version also hung. The owned-entry installer backs up the actual previous file, compares every unrelated loader, checks source and installed bytes, and requires Roblox to be closed for this update. No running-client injection is part of installation.

See [the full feature inventory](FEATURES-6.3.md) for defaults, dependencies and per-feature limitations.
