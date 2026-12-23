# Violence District Hub 2.0.0-rc.50

## Live-evidence parry and zombie reliability release

rc.50 is based on the verified rc.49 live diagnostic session from December 23, 2026.

### Auto Parry
- Broadens melee cue recognition beyond four pinned animation IDs.
- Recognizes named melee attacks and carefully bounded non-looping Action-priority attack fallbacks.
- Excludes common locomotion, interaction, recovery, equipment, stun and utility animations from the fallback path.
- Scores concurrent animation tracks by cue confidence instead of choosing the youngest recognized track.
- Uses a wider but bounded impact lead for real latency/jitter and fast lunges.
- Relaxes facing requirements at close range so side-angle melee strikes are not missed.
- Adds a tiny wind-up guard against frame-zero waste while preserving point-blank emergency response.
- Ends correlated pending attempts immediately on the server result instead of holding the action owner unnecessarily.
- Allows cooldown uncertainty to clear as soon as the native controller reports ready.
- Polls at frame cadence whenever Auto Parry is enabled, including before the dagger has already been cached.
- Adds cue-kind/confidence diagnostics and fixes provisional-attempt cleanup.

### Zombie ESP
The rc.49 live session discovered 11 zombie candidates but rendered 0; all recorded suppressions were `unknown-state`.

rc.50 therefore:
- accepts live velocity/MoveDirection as immediate activation evidence;
- supports server-driven, anchored generic wave rigs whose position changes without an explicit Zombie tag;
- accepts sustained net travel after two replicated motion samples;
- continues to reject a one-off reposition and in-place bobbing;
- preserves explicit dormant, sleeping, dead and disabled state precedence;
- preserves the user's Zombie ESP OFF setting and player-character exclusions.

## Validation
The release gate uses pinned official Luau, compiles every hub source plus generated rc.50 artifacts, runs dedicated rc.50 Auto Parry and zombie regressions, and executes the entire generated hub in deterministic Roblox fixtures.

The live session was used for diagnosis. The rc.50 changes themselves are fixture/release-gate verified until a fresh in-game session provides post-release evidence.
