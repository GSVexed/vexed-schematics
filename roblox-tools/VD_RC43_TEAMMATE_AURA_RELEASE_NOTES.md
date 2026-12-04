# Violence District Hub 2.0.0-rc.43 — teammate aura recovery

This release addresses intermittent survivor-outline losses while preserving the rc.42 shield, combat, movement, input and UI behavior.

## Changes
- Player range follows the current local character during a round, with camera fallback only when that root is unavailable. Camera-only intro, spectator and zoom changes no longer discard nearby teammates as outside the configured range. Object range still follows the camera.
- Repair owned Highlights that become disabled, detached, destroyed, incorrectly targeted or switched away from through-wall outline mode. Recreate destroyed objects instead of trying to reparent locked instances.
- Repair the owned visual root and damaged name tags/labels. Stable views are reused; no blanket periodic rebuild.
- Retire stale character models when Player.Character changes, including a missed CharacterAdded event. Reconcile the current model after it returns to Workspace.
- Preserve explicit OFF, actual death/escape, spectator/lobby, configured distance, hollow outlines, real usernames and the existing short missing-role grace.
- Give each player an anonymous session-local slot and character generation for relevant visual events. Record repair reasons and bounded state-change health observations, including visible body-part counts and native child Highlights. These observations do not prove that a pixel drew.

## Evidence and limits
A private review of the newest four existing rc.42 sessions found no recorder drops or storage errors. Recorded aura range flicker appeared during large intro-camera changes. Other reported later disappearances cannot all be attributed from rc.42's instance-existence-only visibility records; rc.43 repairs additional reproduced lifecycle failures and improves that evidence.

The shield attempt in the latest retained match had a genuine matched killerstun receipt around 3.31 seconds of native rush age. Its configured 1.5-second ramp was read back locally; sampled speed and the later Charge do not establish extra requested speed, a pre-three-second server boost, or a four-second burst. Existing shield settings and the original three-second stun cue are preserved.

Self-unhook research is separate from this release. No guaranteed-self-unhook setting has been added or advertised.

## Verification
The new teammate suite replays camera displacement, actual range, disabled/wrong-target/destroyed/detached Highlight, destroyed visual root/tag/label, character streaming/replacement, late ownership of a generic rig, OFF/dead/escaped/spectator and bounded telemetry. It passes 13 cases and 51 assertions on rc.43; the saved rc.42 visual source fails 11 of these cases.

The release gate also runs the pinned official Luau compiler, 370-check actual-bundle integration, existing UI/visual, combat, skill/input, native shield timing/ownership, high-ping pallet, checksum and rollback regressions. Earlier expected-baseline failures are negative controls.

Code/fixture verification is not a claim that every native render disappearance or server mechanic is solved in live play. Install only for fresh VD joins, preserve exact rc.42 rollback and other games' autoexecs.
