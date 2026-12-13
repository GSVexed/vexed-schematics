# Walls Hub 5.0.5 RC6

E toggles Ore Finder when the game has not consumed the key and a text field is not focused. Backquote (the key above Tab) and Right Shift exclusively toggle the hub menu, even when Roblox marks input processed. Right Ctrl is unbound. Z still toggles World ESP.

The E toggle has a 0.18-second debounce. Existing unlimited-distance replicated-player ESP, ore discovery, aim, settings, UI and terrain safeguards are unchanged. Pinned fallback v5.0.4 RC5 is preserved.

E can still overlap with native interactions if Roblox does not mark their key events processed. This is an inherent risk of a global E hotkey.

Ore finder polish: group mesh pieces under their semantic deposit model, emit one outline/label per resource, derive material names from actual object names/prompts/resource attributes, and discover mineable nodes named Iron/GoldRock/Copper or exposing mining prompts. Ore models remain opt-in with an independent range and no remotes. Existing terrain and player ESP behaviour stays unchanged.
