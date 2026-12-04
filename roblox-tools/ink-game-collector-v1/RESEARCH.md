# Ink Game hub investigation — initial scope, 4 December 2026

The collector comes first. Live client evidence is needed before implementing mechanics or describing any assistance feature as working. The first recording should begin in the lobby, include ordinary rounds and, if reached naturally, at least one Mingle/Power Hold duel. Practice and later matches can fill gaps for powers, items, endings and rounds that did not occur.

## Public-source reconnaissance

These are static inspections. None of the third-party scripts was executed or included in the collector.

| Project/source | What was accessible | Meaning for this project |
| --- | --- | --- |
| [Voidware entry](https://github.com/VapeVoidware/VW-Add/blob/0ccd82bb0c25552583c1c32229b01ed533193d57/inkgame.lua), [loader](https://github.com/VapeVoidware/VW-Add/blob/0ccd82bb0c25552583c1c32229b01ed533193d57/inkgame2.lua) | Readable entry/loader; loader has an `IS_DOWN` flag and its own instability messaging. The large game implementation begins with a Luraph protection header. | A public repository/loader is not equivalent to readable feature source or proof of current functionality. Main behavior cannot be established from that loader. |
| [Ringta entry](https://github.com/wefwef34/inkgames.github.io/blob/main/ringta.lua), [rewrite entry](https://github.com/wefwef34/inkgamesrewrite.github.io/blob/main/ringta.lua) | First entry redirects to the rewrite; the rewrite redirects to a hosted payload. | The public GitHub files inspected are loader chains. They provide no inspectable QTE implementation. |
| [Reviv3 InkGame](https://github.com/Have3165/Reviv3-Hub/blob/main/InkGame) | File begins with a MoonSec protection header. | Protected published code; no clear QTE source established. |
| AlexScriptX path circulated in public listings | The referenced `Ink Game by AlexScriptX.lua` path returned 404 when fetched. | Treat that path as unavailable, without concluding that every mirror/project version is unavailable. |

Readable third-party implementations, if located later, can be compared with the current captured bytecode/UI evidence. Listing claims such as “Auto QTE” or “Auto Win” will remain unverified until the actual implementation and current result can be checked. No protected payload has been unpacked, no key system has been bypassed, and no third-party implementation has been copied.

## Feature priorities after the recording

| Priority | Candidate behavior | Evidence required |
| --- | --- | --- |
| 1 | A shared QTE handler for the matching-key duels wherever the same mechanic appears | Current prompt structures, allowed key set, ring movement, timing window, manual input samples, success/failure feedback and mode differences. |
| 2 | Round-aware assistance that activates only in the matching round and cleans up on transition | Actual round/role/life state signals, character replacement and teleport behavior. |
| 3 | Timing aids for Dalgona, Tug of War, Jump Rope and other encountered minigames | Current game modules, visible indicators and outcome signals for each separate mechanic. |
| 4 | Useful outlines and compact labels for current round objects | Replicated instance/tag identities, role, alive state, streaming/removal behavior. |
| 5 | Combat/power/cooldown feedback and targeted quality-of-life controls | Current cooldown, stamina, injury, animation and authoritative result signals. |
| 6 | A compact, polished hub | Right Shift toggle, clear version, saved settings, per-feature OFF options and clean unload. |

Features affecting hit results, cooldowns, damage, rewards or authority need verified game evidence. A displayed animation or locally changed bar does not establish a server-accepted effect. Start with the feature the user specifically misses: dependable current QTE handling. Add features only when their behavior is supported by the recording and subsequent testing.

The collector does not yet contain an auto-fight/QTE solver or gameplay modifications. Its output will be used for offline analysis; bytecode recovery and reconstruction do not guarantee that a decompiler can reconstruct every function perfectly.

## First implementation

The recovered current HBGQTE module supplies the exact active-button structure and acceptance/expiry rules. The first hub release uses that contract with ordinary key input, and includes breathing, rope-balance, traffic-light and glass adapters from the captured client implementations. See [the release instructions](../README-ink-game-hub-v1.md) for implemented scope and live-test limits. Third-party protected payloads were not reused.
