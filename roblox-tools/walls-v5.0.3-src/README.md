# Vexed Walls Hub v5.0.3-rc4

This is a candidate building on 5.0.2-rc3 with two independently scoped improvements:

1. Player ESP range defaults to 60,000 studs (configurable to 120,000) on a one-time settings migration. The observer for ESP follows freecam when it is active rather than always using the avatar position; nested streamed rig parts are accepted only when not inside an Accessory or Tool. Read-only player coverage reports distinguish missing characters/roots from missing outlines.
2. Ore Finder is a separate opt-in feature (Right Ctrl toggles; Backquote / Right Shift still toggle the hub). Visuals includes category filters for drillable deposits, mineable ore nodes, labels and range. The finder uses conservative names/tags/resource attributes, incremental streaming-aware scans, bounded outline budgets and diagnostic visibility. It does not scan through server-only data, mine resources, place drills or write terrain.

Default Ore Finder is OFF to protect performance and avoid noisy scans. User settings persist. Existing World ESP and unrelated game autoexec are unchanged.

The classification rules require in-game observation to verify internal ore model naming. All simulated tests and static compilation must pass before main/autoexec promotion. Offline tests do not certify actual on-screen rendering at distant positions.
