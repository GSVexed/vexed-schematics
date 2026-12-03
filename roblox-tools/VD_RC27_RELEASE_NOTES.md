# Violence District Hub 2.0.0-rc.27

## Release scope

rc.27 integrates the rc.26 hub and both pinned helpers into one reproducible,
versioned payload. It fixes concrete shield timing/ownership defects, strengthens
native combat and input handling, rebuilds UI/settings/ESP lifecycle behavior,
and adds bounded diagnostics and an immutable checksum-verifying bootstrap.

**This remains a release candidate.** Native client defects and deterministic
behavior are verified. No new live match was injected or collected to manufacture
server-side claims. Four-second burst support, early stun, ghost-hit elimination
and actual post-collision recovery remain live acceptance items.

## Shield: important corrections

The old four-second matcher selected the renderer's numeric `3` used to scale
a terrain ray, not its charged-duration timer. rc.27 uses the native renderer's
exact timing upvalues, with live identity and source-profile checks. Unknown
profiles fail closed. No constant writes remain.

The old readiness matcher could select the sequence counter when it became
three. rc.27 targets the exact readiness slot and never scans arbitrary numeric
upvalues for a match. The previous match's sequence mismatch and later fractional
sequences are consistent with this failure, but the logs do not directly prove
which slot rc.26 wrote.

An accepted attempt now owns only its first native movement constraint. A matched
`RushStop` permanently revokes correction ownership, with **zero velocity
restoration writes on that stop path**. Reappearing coast constraints do not
restart the attempt. Duplicate, stale-sequence and wrong-character messages are
ignored. If the original constraint lingers for 250 ms after the matched server
stop, a verified native stop closure may be retried once; native code retains
responsibility for animations, cooldown, camera and control cleanup.

The UI and report separate the requested four-second target, native patch
readback, observed Charge-to-stop receipt interval and server stop reason.
`burstVerifiedByServer` stays false without stronger authoritative timing proof.
The previous fully observed charged interval was **3.147 seconds**. Wall reasons
remain `wall`, rather than the old parser's `unknown`.

Contact evidence records bounded native contact-box/wall observations, physical
speed, target eligibility and accepted-attempt identity. Saturated/estimated
geometry is labelled. A carried-survivor release is recorded as an observation,
not attributed automatically to the shield.

### Body-based pickup guide

The optional guide tracks an actual downed survivor using the current native
health threshold. Selection remains stable during an accepted manual rush.
Carried bodies continue moving with their real position. A carrier is identified
only from a physical joint plus native carrying state; an observed pickup also
requires the matching native `killercarry` animation. Unknown links remain
unknown. Route obstruction, vertical mismatch and relative-motion approach
estimates are explicit. There is no invented pickup countdown, forced rush,
automated steering toward a body or guaranteed-save indicator.

## Preserved features and improvements

| Area | rc.27 implementation | Verification boundary |
|---|---|---|
| Riot Shield | Exact native timer slots, accepted-attempt ownership, stop cleanup, preserved independent experimental controls | Mounted regressions; four-second/early-stun/server recovery unverified |
| Auto-pallet | Native `startPalletDrop` only; path, height, reversal and committed-attack guards; bounded latency summaries | Latest rc.26 case was a clean observed outcome; no rc.27 success-rate claim |
| Twist of Fate | Native safe origin and projectile hull checks; one prepared aim; recheck before send; ambiguous receipts unassigned | Corrected client geometry and attribution; server hit/save rate unverified |
| Flashlight | Preserved item-specific facing/aim support and native gating | Client alignment is not a server blind receipt |
| Parrying Dagger | Scoped current-item listeners, native cooldown, same-character results and shared input ownership | Native result distinguished from animation/reset; prevented damage not assumed |
| Skill checks | Fresh supported native challenge required; exclusive synthetic input pulses | Unsupported contexts fail closed; no universal-perfect claim |
| Abysswalker crouch | Exact Dark Severance cue, Left Ctrl, vertical/native-action guards and bounded release/reset behavior | `Crouchingserver` distinguished from local crouch; live dodge effectiveness pending |
| Vaults and movement | Shift/native sprint controls fast vault; slow vault preserved; haste yields to shield/actions; safe recovery gates | 2% haste and no-fall remain experimental local assistance |
| Camera/input | Shared input ownership, paired release and retry, safe focus/typing/respawn/unload, native aim FOV preserved | Whole-bundle lifecycle fixtures; real executor behavior still matters |
| ESP | Hollow outlines for all categories; bounded actual-window edges; generator reset/removal; awake-zombie round memory; player ownership precedence | Actual mounted view/transition tests; live visual soak pending |
| UI/settings | Seven responsive dark/gold pages, numeric-entry fixes, stable page switching, clear TEST/WAIT states, schema-4 backup/migration | Mounted trees and fixture previews at 720p/1080p, not live Roblox screenshots |
| Anti-AFK | Retained inside the Violence District universe guard | No unrelated game or OS changes |
| Diagnostics | Privacy filtering, separate session identity, bounded queues/samples, frame and module timing summaries | Correlation is not causation; no live rc.27 performance comparison |

The native left mouse arming behavior for auto-pallet, Right Shift menu toggle,
Left Ctrl crouch, RMB look, saved color controls and per-category OFF/AURA/+TAG
choices remain available. Existing explicit OFF settings and valid custom values
survive migration. A menu binding that conflicts with Left Ctrl migrates to
Right Shift.

## Performance and lifecycle

UI live text redraw is throttled to 4 Hz and native shield graphics to 20 Hz.
Input, skill-check and flashlight controls that require frame synchronization
remain synchronized. Gun outcome observation is bounded at 10 Hz; the guide
evaluates one selected route at 5 Hz. ESP uses capped registries, cached colors,
reused views and bounded window edges. Completed or removed targets release
their owned instances.

Native shield introspection is requested on meaningful controller/settings/
acceptance changes, processed in bounded slices with a 1.5 ms target and finite
item count, and measured separately from the initial heap snapshot. The snapshot
itself is executor-owned and cannot be guaranteed to fit that slice budget.

Frame statistics use a fixed 240-sample ring; module timing uses fixed histogram
buckets. Reports identify exact recent frame percentiles versus bucket upper
bounds for module percentiles. Recorder retention, queues and flush backoff stay
bounded. Reexecute/unload releases signals, GUI instances, owned input and owned
properties without replacing later external property changes.

These are structural and deterministic improvements, **not a measured FPS gain**.
There is no comparable live rc.27 session from which to claim one.

## Evidence used, without recollection

The original rc.26 payload was re-verified from the private transfer branch
`vd-hub-diagnostics-47010394529`. Compressed SHA-256:
`9fe1fd37a3eb7a78981424ea1da2fc15ecb26ee954a770e15139a5badef5fc51`.
Decoded SHA-256:
`1bbf6d656156fe41a391de9ca90a41208d0be1f8619b6f719afbb675e6a2ff60`.

All four sessions report rc.26 build `20261203d`; their timelines remain
separate. The main 594.24-second match contains 1,607 records, zero dropped
records and zero recorder failures. Its six accepted shield rushes received
50-second cooldowns: three `killerstun`, two `wall`, one `charged`. Exact target
geometry was missing, so the user's reported ghost hit cannot be assigned to one
cause from that capture.

The latest pallet attempt was accepted at approximately **74.3 ms**, had a stun
observation at approximately **161 ms**, and no observed damage in its recorded
outcome window. The older 63/217/418 ms drop/damage/stun trade is a separate
historical case, not the latest result.

Evidence links:

- [Updated master plan](VD_RC27_MASTER_OVERHAUL_RESEARCH_PLAN.md).
- [Verified transfer run](https://github.com/GSVexed/chatgpt-minecraft-testlab/actions/runs/47010394529) (private).
- [Original focused audit](https://github.com/GSVexed/chatgpt-minecraft-testlab/actions/runs/47010708858) (private).
- [Sanitized session summary](violence-district-hub/evidence/rc26-verified-summary.json).
- [Offline archive verifier](violence-district-hub/tests/rc27_archive_audit.py).

No raw private capture, usernames, object paths, coordinates, API keys or broad
remote dumps are included in this public release.

### Focused perk research

The primary catalogue captured on 2 December 2026, place version 11007, supports
**Quick Recovery + We're Stronger Together + On Screen Fear** as a conditional
pickup-rescue starting build, not a proven optimal Ranked build:

- Quick Recovery: a fast or medium **window** vault grants 30% normal movement
  haste for three seconds, with 70/65/60 seconds of Winded by tier. It helps
  reposition near a body when a suitable window exists.
- We're Stronger Together: the 30-stud survivor proximity condition grants
  4/5/6% normal movement haste to survivors in range. The defensible rescue use
  is helping a freed teammate escape while staying nearby.
- On Screen Fear: inside the killer's actual Terror Radius while not in native
  chase, 1/2/3% normal movement haste helps staging. Killer facing is not a
  replacement for those native conditions.

Heads Up can replace Quick Recovery when no suitable window exists: the killer
entering 50 studs grants 10/15/20% movement haste for three seconds, once in the
same chase, and applies 50 seconds of Winded. It may trigger too early. It shares
the Winded restriction, so these are not independent chained bursts.

The inspected native shield sets independent movement targets. No examined
code proves these ordinary haste perks accelerate fixed shield `RushVelocity`,
reduce server stun readiness or guarantee a carry release. No unsupported new
patch-note claim is made.

## Reproduce validation

Use the official Luau repository at commit
`97b2f4bf9cd935bed666f3e643a3b749b4d22f38`, building `luau` and `luau-compile`.
Then run:

```bash
python3 roblox-tools/violence-district-hub/tests/validate_rc27.py \
  --luau /absolute/path/to/luau \
  --compile /absolute/path/to/luau-compile \
  --check-git-isolation --output /tmp/rc27-validation.json
```

The gate compiles every source module and the full generated hub; once the
release manifest exists, it also compiles and checks the immutable bootstrap.
It executes the actual client modules and complete bundle in deterministic
engine fixtures. It verifies settings, input/cursor lifecycle, shield protocol
and timing selection, combat geometry, body guidance, UI/ESP transitions,
checksum rejection and wrong-game isolation. The exact CI JSON is attached to
the GitHub release; assertion counts are separate suite measures, not a count
of independently validated live features.

## Installation, integrity and rollback

The versioned autoexec is the intended entry point. It checks
`game.GameId == 6739698191` before fetching anything, downloads only the payload
commit in `violence-district-rc27-release.json`, and verifies the payload's
SHA-256 **before** compiling it. Teleport queues retain that immutable identity.
It does not fetch mutable helper modules or execute in FERAL/Jailbreak.

The separately tested Windows installer targets only
`%LOCALAPPDATA%\Potassium\autoexec\VexedViolenceDistrictHub.lua` on the existing
approved runner. It checks the reviewed prior rc.26 bootstrap hash, verifies
both release downloads, rejects ambiguous or linked targets, creates a unique
verified backup outside autoexec, atomically replaces the one file, and verifies
all other autoexec files remain byte-identical. Installation changes **future
joins only** and does not inject into an active match. Installation completion
is reported separately from publication after the runner confirms the hashes.

Rollback bytes and a manifest are retained under a unique
`%LOCALAPPDATA%\ChatGPT-PCLab\backups\violence-district-rc27-...` folder. Restore
the backed-up `VexedViolenceDistrictHub.lua` to the same one autoexec filename
while the executor is not loading it; verify its SHA-256 is
`4969e7bb007d63eddf84fcab1f2998a746de8c27c5c88ed5afaae609c9be2599`.
Use a future join to activate the rollback. No other autoexec file needs editing.

The prior versioned rc.26 hub and bootstrap, and the legacy default hub file,
are unchanged. The release manifest includes the pinned payload commit and
both new hashes; no mutable branch is part of the verified bootstrap chain.
