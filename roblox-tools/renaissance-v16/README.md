# FERAL Renaissance 16.5.0-rc1

Cleanup release based on 16.4.3 and the later desktop-helper idle-write fix.

The infinite-stamina/local-conservation controls, the experimental endurance movement override, and the obsolete Turtle/Crusher trial have been removed. Native stamina, fatigue and movement observations remain available to recovery, diagnostics and Territory. Existing settings retain their remaining ON/OFF preferences and discard the retired options.

Outline ESP and Name Tags now allocate objects independently and only when enabled. Selecting the current menu tab avoids rebuilding it and writing settings again. An initially disabled hearing feature avoids listener setup. Diagnostic save/encoding failures stay inside diagnostics, failed clipboard fallback reports its actual result, and paused recording avoids unnecessary snapshots.

Territory shutdown now attempts all input restoration and listener cleanup even if one native step fails. A candidate whose GUI disappears while staged cannot activate invisibly. Held left-mouse bite controls, normal minigame priority, rollback versions and Territory's default OFF are preserved.

- [Release and rollback](docs/RELEASE.md)
- [Current feature matrix](docs/FEATURE_MATRIX.md)
- [Verification record](docs/CLEANUP_VERIFICATION.json)
- [Regression results](test-results.json)
- [Historical build investigation](docs/INVESTIGATION.md)

## Reproduce the release checks

Use the official Luau source commit `97b2f4bf9cd935bed666f3e643a3b749b4d22f38`, matching the validation workflow.

```sh
python3 roblox-tools/renaissance-v16/build.py
python3 roblox-tools/renaissance-v16/build_loader.py --source-ref SOURCE_COMMIT_SHA
python3 roblox-tools/renaissance-v16/run_tests.py --luau /path/to/luau --compiler /path/to/luau-compile
```

The loader pins an immutable source commit and checks the bundle identity before replacing an active hub. The release gate requires the loader, all expected modules, deterministic artifacts and passing behavioral scenarios. Mocked checks do not prove live gameplay results or a real FPS improvement.

The Windows helper source includes the idle-write fix and its installer accepts the 16.5 release. Installation and gameplay checks are separate from source/build validation; see the [helper notes](helper/IDLE_FIX.md).
