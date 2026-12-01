# FERAL Renaissance 16.5.1-rc1 feature matrix

The active registry has 27 retained entries. Territory remains integrated and OFF by default. Native stamina observations remain available for diagnostics and normal navigation; the stamina mutation features are removed.

Client simulations verify code behavior, cleanup and packaging. They do not establish live server acceptance, combat damage, recovery multipliers or FPS gains.

| Feature | Status | Evidence and limits |
|---|---|---|
| Active Recovery + Fast Effects | observations refined; gameplay pending | Native combat countdown, separate combat HP observations, manual Rest measurements and actual configured Rest factors; no server-accepted combat healing claim. |
| Fast Negative-Effect Recovery | observations refined; gameplay pending | Conditions are measured independently. Native REST_MULT is read, never overwritten; missing amounts are not treated as cures. |
| Roblox Anti-AFK | preserved; gameplay pending | existing behavior retained; full source compiled |
| Survival Bonus AFK | preserved; gameplay pending | existing behavior retained; full source compiled |
| Automatic Minigames | adapted; gameplay pending | Existing GrabV2 automation preserved; serverPress unchanged; new wrestling/open-panel interactions protected and manual. |
| Auto Escape | preserved; gameplay pending | existing behavior retained; full source compiled |
| Bite Reach | preserved; gameplay pending | Existing reversible expanded client geometry retained; no guaranteed server range or hit acceptance. |
| Bite Range Helper | preserved; gameplay pending | existing behavior retained; full source compiled |
| Adaptive Faster Bites | adapted; gameplay pending | 2415 checked interface restored; remove double adaptive scaling; native positive-feedback governor preserved. |
| Hold to Repeat Bites | adapted; gameplay pending | Epoch revocation, restart handshake, stale-sequence rejection, protected pauses, guarded offers; 60-second simulated repeat and lifecycle tests. |
| Auto Bite | preserved; gameplay pending | existing behavior retained; full source compiled |
| Combat Core | preserved; gameplay pending | existing behavior retained; full source compiled |
| Climb Assist | preserved; gameplay pending | existing behavior retained; full source compiled |
| Flight Assistance | preserved; gameplay pending | existing behavior retained; full source compiled |
| Movement Assistance | preserved; gameplay pending | existing behavior retained; full source compiled |
| Speed Assistance | preserved; gameplay pending | existing behavior retained; full source compiled |
| Jump / Leap Assistance | preserved; gameplay pending | existing behavior retained; full source compiled |
| Zoom Unlock | preserved; gameplay pending | existing behavior retained; full source compiled |
| Outline ESP | allocation and lifecycle fixed; gameplay pending | Objects exist only while their individual feature is enabled. Independent toggles, reload and shutdown behavior verified in the mocked client. |
| Faction / Health Colours | preserved; gameplay pending | existing behavior retained; full source compiled |
| Name Tags | allocation and lifecycle fixed; gameplay pending | Objects exist only while their individual feature is enabled. Independent toggles, reload and shutdown behavior verified in the mocked client. |
| Extended Proximity Hearing | disabled-start overhead removed; gameplay pending | Explicit OFF avoids initial player/character listeners. Later enable and shutdown are covered by client regressions; audible range remains a live observation. |
| Long-Range Player Finder | preserved; gameplay pending | existing behavior retained; full source compiled |
| Right Shift Menu Toggle | preserved; gameplay pending | existing behavior retained; full source compiled |
| Saved Settings | preserved; gameplay pending | existing behavior retained; full source compiled |
| Move During Charge | native HUD presentation repaired; gameplay pending | Full native cap/plate, sprint/Burst colours, icon tint and pop; current-gait restoration and isolated failure handling. Audited 2412/2415 movement and native fatigue constraints retained. |
| Smart Crusher Release | adapted; gameplay pending | Audited 2415 layouts admitted; current profile/player/remote validation and native fatigue constraints retained. |
| Integrated Territory 0.8.0 | gait guard adapted; journeys pending | All 12 integrated modules recovered and compiled; current scaled gait interface restored; navigation/hunting/care remain native and need live journey validation. |

## Removed

- **Local Stamina Conservation / infinite stamina**: Old debug flag is Studio-only in audited 2415. Local consumption edits did not establish unlimited server stamina; user requested removal.
- **Endurance Movement (experimental)**: Retired the unverified default-on WalkSpeed/direction workaround along with the stamina feature; native movement owns fatigue behavior.
- **Turtle/Crusher trial**: Visible action rejected every audited build except 2412; removed the obsolete experiment and its delayed requests.
