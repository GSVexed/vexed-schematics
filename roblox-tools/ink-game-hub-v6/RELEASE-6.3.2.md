# Ink Hub 6.3.2 — RLGL cleanup and evidence reliability

This release preserves all 26 feature defaults, saved preferences, UI controls and gameplay assistance. It fixes reproducible cleanup and evidence defects; it is not a proven repair for the Windows hang reported on 6.3.1.

## Changes

- The RLGL brake owns its original speed before a native assignment. Cancellation during a property hook cannot execute a later Move. Property transitions serialize; a suspended Move still permits immediate speed restoration on unload. Generation checks and the redlight-specific input permission reject cancelled work.
- A failed native speed read during release retains the restoration value and humanoid for bounded delayed recovery. An unknown speed is no longer mistaken for a newer native value. Restoration never overwrites an observed nonzero native speed.
- Brake read/write/Move exceptions retain the operation, bounded original error and occurrence time through adapter disposal and into the existing incident packet. Pending restoration is displayed as pending, rather than claiming native movement was retained.
- Adapter constructors and uncaught runtime failures retain their original error and occurrence time. Sampled native and adapter errors no longer mask one another.
- The independent 1 Hz producer exposes supervisor timing, prior successful transport timing, sampling state and diagnostic-read failures. Encoder failures and oversized packets explicitly stop it instead of silently continuing without coverage.
- A slow/failed console or encoder writes one deferred producer-stop journal (at most 2048 bytes, one write/readback, no retry). No recurring disk heartbeat, extra console call, bridge polling or native capture is added. Startup's informational print is protected so a failed console cannot abort supervisor initialization.
- The companion pickup reads only the exact producer journal in the known Potassium workspace after every RobloxPlayerBeta process exits. It validates size, linked paths, schema, reason, pin, process time and recovered session where available. Missing or unmatched journals remain missing coverage. Cached console collection is not invalidated.

## Validation

The release validation requires 29 runtime/UI/lifecycle fixture processes, eight mechanic suites, the playable regression and historical isolation regression: 39 processes. New regressions cover reentrant property cancellation/cleanup, native brake read/write/Move errors, permission changes, failed speed reads after unload, real brake error delivery after disposal, concurrent error retention, producer encoding/console failures, journal readback and storage failure isolation. A compatibility fixture uses the classes observed in lobby revision8231: UnreliableRemoteEvent feedback, Christmas round naming, no lobby traffic indicator, and an indicator streaming in during an active round. This confirms those specific contracts without claiming all updated minigames were observed live. Existing tests include genuine yielding Move/input calls, 216,000 simulated frames, 360 round visits, 20 respawns, 25,000 effects and full cleanup.

Property-hook interleaving fixtures do not claim ordinary Roblox property assignment yields; standard Luau rejects yielding across a metamethod. The separate suspended-Move fixture uses an actual yielding function call. Neither fixture recreates the reported native hang.

Companion evidence tests include 25 producer-journal validation/file cases, the 15 existing console recovery cases and exporter identity/redaction/healthy-suppression self-tests. CI must also reproduce the build, compile both bootstraps/all 14 modules and verify every immutable component byte and manifest hash.

## Limits and installation

The latest archived 6.3.1 incident confirms Windows AppHang1002, not a faulting Lua instruction or native module. Its 96.595-second evidence gap remains unexplained. A producer-stop journal proves only the named producer stop; it does not prove the cause of Roblox freezing. A stopped scheduler/process may prevent both pulses and the journal from running. The known workspace location must contain the file for passive recovery; its absence is reported without inferring a cause.

No in-game test, injection, debugger, native dump, process termination or unrelated loader change is required by this release. Publishing source does not install it. Install only after validation and with Roblox closed; preserve the exact existing owned Ink file and verify every unrelated loader is unchanged.

Rollback: installed 6.3.1 release `d6a155bac7e87ff45ed5599840a29deaaca6f529`, autoexec SHA256 `d1989224775a0e71bd18737f851f07dea304df457e495bfe669f5f34edc002d1`. That version has also hung; rollback is not a stability claim. See [all 26 feature settings](FEATURES-6.3.md).
