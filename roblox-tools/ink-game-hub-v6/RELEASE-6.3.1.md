# Ink Hub 6.3.1 — pre-play diagnostic maintenance

This keeps all 26 settings, defaults and gameplay assistance from 6.3.0. The changes are narrow and source-confirmed:

- Native input API exceptions now retain the exact operation, bounded original error and occurrence time. Evidence survives subsequent successful input and round-adapter disposal for the engine's lifetime, and reaches the existing private incident pipeline without additional transport calls.
- Sampled activity reports now use the actually executing adapter. An idle worker is reported as idle rather than naming the last completed adapter.
- A stopped gameplay worker cannot publish an ACTIVE status after a yielding call returns.

The added integration regression forces a genuine backend exception through the shipped Sender, verifies release/recovery and checks the next incident packet. The existing incident fixture also rejects a false active-adapter report. All existing lifecycle, long-session and minigame regressions remain required: 24 runtime fixtures, eight mechanic suites, playable and historical-isolation fixtures (34 processes).

See [all 26 settings and their dependencies](FEATURES-6.3.md) and [the architecture audit and test limitations](RELEASE-6.3.md). This maintenance build has no full-match stability claim. A sampled last operation or high memory still cannot prove the cause of a native Roblox hang. Automatic collection uses independent Windows sampling plus a bounded 1 Hz activity packet; native memory captures and Potassium polling remain off by default.

The manifest identifies every shipped byte and the immutable component commit. CI must verify both before installation. The installer preserves the owned prior Ink file and all unrelated loaders, and defers while any Roblox client remains open. The exact archived 6.2.0 release remains available in the manifest as the current installed-version rollback; validated 6.3.0 is also preserved at commit `9f48aee87b845ab2c3115f42c6a1be499f9cbbd4`.
