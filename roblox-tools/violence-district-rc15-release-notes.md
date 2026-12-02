# Violence District Hub v2.0.0-rc.15 (20261202l)

Candidate source: \`roblox-tools/violence-district-hub-v2.0.0-rc.15.lua\`.
Previous release: rc.14, retained unchanged for rollback.

## Changes
- Add a compact fourth Assistance movement card: **Shield steering +**. It is on by default when no saved value exists, and remains user-toggleable.
- During an active native Riot Shield rush, observe the game's \`RushVelocity\` \`LinearVelocity\` on the player's own character. Bias its **horizontal direction only** toward the player's actual MoveDirection, or the camera's manually controlled heading when the native rush suppresses movement input.
- Limit additional rotation to 10 degrees/second in normal rush and 14 degrees/second during higher-speed charge, reject turns with >78 degrees heading difference, and preserve velocity magnitude and Y component. Do not touch cooldowns, stun timing, hitbox, remotes, camera CFrame or teleport.
- Observe named Riot Shield server signals and periodically log actual speed/correction evidence. Do not create automatic steering toward killer, forced activation or a rescue overlay.
- Add bounded recent decision context to damage receipts so we can distinguish non-armed pallet encounters, uncertain predictions and actual pending drops. Do not loosen native pallet decision safety.
- Preserve rc.14 teammate/zombie distinction, validated Twist of Fate firing logic, auto parry, skill checks, camera and movement controls.

## What is verified / not verified
- Source changes can be checked offline for Luau syntax and release invariants. 
- A script-level correction request is not a server-confirmed turn benefit. Native physics ownership or server reconciliation can ignore/correct the vector. The next shield test determines whether it has an actual gameplay effect.
- There were no Riot Shield activation/turn/stun records in the 16:13 retrieval; this version adds targeted telemetry.
- rc.14 is retained as a rollback if the experimental boost causes jitter or worsens server hit behaviour.
