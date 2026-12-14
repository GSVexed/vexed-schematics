# Walls 5.0.36-rc37 — full reliability and performance polish

Candidate development source. The stable release remains RC36 until scoped tests, official Luau compilation, Potassium compilation and public-loader/autoexec preflight pass.

Scope:
1. Spawn-first player/zombie ESP discovery; fix urgent queue forward reference; robust positive-life transitions and untracked-nearby diagnostics.
2. Profile/optimise broad wildlife recovery with close-lane independence, fair bounded scans, and independently registered frame-time metrics.
3. Projectile-only aim visual; no additional gun aiming point/status overlay; validate weapon evidence.
4. Player/faction visual lifecycle, ore filtering and sector confidence; preserve user settings and add last-known-good fallback.
5. Live health coverage vs static startup health, safe camera/menu interactions, precise release rollback.
