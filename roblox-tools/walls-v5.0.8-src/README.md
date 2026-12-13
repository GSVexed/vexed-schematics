# Walls Hub 5.0.8 RC9: interaction-safe E + working UK backquote menu

The E key belongs to the game's normal interactions. Ore Finder only toggles after a **short, unused E tap**, never while an E-bound ProximityPrompt is shown or being held, the game consumes the input, a text box/menu is focused, or a visible custom E interaction is offered. ProximityPromptService events enforce a cooldown after triggering/hiding an E prompt. The ore dropdown and menu button remain functional.

The UK keyboard check found both `Enum.KeyCode.Backquote` and `Enum.KeyCode.Tilde` display as `\`` on the target Windows Roblox client. The menu now accepts **both** codes, registers a dedicated high-priority ContextActionService action for them, retains the InputBegan fallback, and keeps **Right Shift** as the other menu shortcut. On unload/reload, the menu action is unbound to avoid duplicate toggles. E can never act as a menu shortcut; Right Ctrl remains unbound. Z still toggles World ESP.

A bounded custom-text scan occurs only on E press/release, never during render loops, and uses a 500-instance budget. Additional private locals are scoped in `do/end` to preserve the successful Potassium 200-local-register compilation fix.

Everything else is identical to v5.0.7 RC8: bow ballistics, all replicated ESP categories without distance limits, ore grouping, saved settings, freecam, terrain streaming and rollback. Tested source compilation and in-game Potassium `loadstring` compilation are gates before installation.

Limitation: an unusual game-specific E action with neither a ProximityPrompt nor any visible E indicator may be indistinguishable from an unused tap.
