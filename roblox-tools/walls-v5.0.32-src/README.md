# Walls Hub 5.0.32-rc33 — responsive evasive-target tracking

Improved existing RMB aim system without any shot/network interception or camera CFrame writes.

- Gun aim now observes true player-root movement relative to the **current camera**, uses a small movement feed-forward capped inside a fraction of the projected head width, and modestly increases calibrated servo response only while a player moves.
- On a sudden direction reversal the projectile motion estimator gives priority to plausible fresh position data, discards stale velocity more quickly and temporarily reduces speculative lead.
- Existing bow/spear native trajectory and manual-fire controls remain unchanged; when a measured projectile lead offset reverses, horizontal lead stops following the prior direction.
- Read-only most recent LMB shot alignment telemetry is included in Utility COPY DIAGNOSTICS.
- Body/corpse aim exclusions, World ESP, saved settings, freecam, menu and native collision behaviour are preserved.

These changes do not alter how Walls' server validates hits, reload timings, or weapon spread. Compile and deterministic tests are required before promotion.
