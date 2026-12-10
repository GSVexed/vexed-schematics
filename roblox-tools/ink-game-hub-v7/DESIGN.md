# Ink Core 7.0.1 — clean-sheet stability design

Ink Core 7 is intentionally not a feature-complete successor to Ink 6.3.2. It is
a smaller runtime for the features the user selected, with 6.3.2 retained as
the installed rollback until this release passes validation.

## Selected scope

- Fight/Brawl QTE, plus the same QTE adapter for Dalgona monkey bars
- Dalgona tracing, composed with QTE through the single input arbiter
- Tug of War timing
- Jump Rope balance and automatic jump
- Glass Bridge replicated evidence and next-panel guidance
- Hide & Seek doors, keys, exits, opposing roles and short nearby names
- Extended zoom, idle protection, saved preferences, automatic round
  recognition, a minimal resizable UI and a complete unload/reset action

## Removed scope

RLGL braking, fear/breathing, lunchbox recovery, Pentathlon, Ddakji, Mingle,
general-purpose player/guard ESP, generic threat tracking, FOV ownership and
the old multi-tab diagnostics surface are absent from the runtime rather than
hidden behind disabled switches.

## Runtime invariants

1. One Heartbeat connection and at most one deferred worker.
2. Every match round owns a fresh scope. A round transition destroys inputs,
   indexes, visuals and event connections before the next scope starts.
3. Event callbacks enqueue constant-time work only. Predicates and tree walks
   run inside a bounded index step.
4. The active round determines the only permitted mechanic modules.
5. Input has one arbiter. Menu, text focus, window focus, respawn, round leave
   and unload release every owned input.
6. A module error disables that module for the current round. It is not
   retried in a hot loop.
7. Slow frames suspend world visuals and indexing. Repeated module budget
   overruns quarantine that module for the current round.
8. Diagnostics are bounded in memory. The independent one-hertz pulse is
   outside Heartbeat and fails closed if encoding or console transport fails.

## Evidence limits

Replicated state is described as evidence, never hidden server truth. Sent
input is not described as a confirmed win. A sampled operation or absent pulse
is not treated as a freeze cause.

## Release gate

- compile every emitted component and both bootstraps;
- reproduce all release hashes;
- exercise round transitions, respawns, focus loss and full unload;
- simulate long sessions and streaming churn under hard index/visual caps;
- prove that removed features and their native hooks are absent;
- preserve the verified 6.3.2 autoexec and 6.3.1 rollback bytes.
