# Vexed Walls Hub v5.0.2-rc3

Focused reliability candidate based on v5.0.1-rc2. Its single-file bundle is the exact UTF-8 concatenation of the 11 ordered modules in manifest.json.

- A right-click started over gameplay UI, repair tools, or the hub menu cannot activate combat aim later in the same gesture. Duplicate release handlers are suppressed.
- Transparent named head hit volumes remain cached without rescanning the rig each frame, while inferred candidate anatomy is still validated.
- CollectionService-tagged hostiles are scanned in round-robin batches (50 normal / 24 during high streaming load), eliminating the fixed first-50 starvation.
- All other functions are inherited from the previous release candidate; v5.0.1 RC2 remains the primary rollback.

Offline Luau compile/unit tests are required before promoting to stable or changing Potassium auto-execute. Such tests do not prove live-game aim accuracy or streaming behavior.
