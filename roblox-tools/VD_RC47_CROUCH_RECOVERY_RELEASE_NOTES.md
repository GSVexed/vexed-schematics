# Violence District Hub 2.0.0-rc.47

Abysswalker crouch release timing and recovery from an older queued loader.

## Crouch timing

The helper previously released at animation phase 1.24 or just 120 ms after a track stop. A current v11011 match recorded acknowledged crouch releases at phases 1.25–1.28 while the animation continued to phase 3.0. One separate hit was recorded while crouch was already acknowledged; early release cannot explain every failure.

The previously captured v11007 native client separates a 0.8-second windup, a basic-attack request marked as a slash, a 0.2-second wait, and a longer recovery loop. Its SlashHitAt callback adjusts animation/recovery timing. This does not expose the last authoritative server hitbox frame.

- Reliable early animation cues use a conservative strike estimate: phase 1.5, an independent real-time floor, a minimum owned hold, measured-ping grace, and a quiet interval after a fresh replicated hit marker.
- Late or uncertain cues fall back to the observed animation recovery. Early track stops cannot bypass the real-time floor; missing stop events are backfilled from IsPlaying.
- Delayed crouch acknowledgement is recorded without an early key-up or duplicate toggle input. Only the actual Crouchingserver attribute confirms crouch.
- Retired tracks cannot repeatedly rearm from stale backfill. A real AnimationPlayed replay can arm again.
- Manual crouch, focus/menu/action locks, death, round end, morph/character changes and unload still release or preserve input ownership appropriately. Missing recovery is bounded by a failsafe.

This aims to preserve distance while avoiding the old short release. It is an evidence-based client estimate, not a proven exact server damage endpoint or guaranteed dodge.

## Loading the current release

An older queued bootstrap can win the startup race and cause a newer autoexec to return because a hub is already active. The new owned loader recognizes only exact known rc44/45/46 identities, verifies both the new payload and exact rollback payload, waits for an idle checkpoint, saves settings, and promotes the session. Duplicate/newer hubs and explicit unload remain respected. Unknown identities, failed verification, busy actions and changed sessions retain the running hub.

## Validation

Official Luau compilation; full inherited regression gate; 372 complete-bundle integration assertions; 17 new crouch scenarios; 14 queued-loader scenarios; scoped module update/rollback fixtures. The new crouch cases demonstrate behavioral failures on the exact rc46 baseline.

The live crouch helper was updated separately between actions in the user's running match, without restarting the whole hub. Exact delivery receipts and private backup distinguish that module update from the full rc47 fresh-join release. rc46 rollback artifacts are unchanged.
