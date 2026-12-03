# VD rc.25 — Riot Shield stall recovery and earlier native pallet-drop decisions

## Verified match evidence

The user's last finished match is not one recording. A full-hub rc.23 -> rc.24 **mid-match** upgrade restarted diagnostics. We verified the four most recent session manifests and **did not merge unrelated timestamps**. The two relevant long sessions are:

| Segment | Local recorder prefix | Duration | Event count | End reason |
|---|---|---:|---:|---|
| Before live hub swap | `20261203_002445` | 489.54 seconds | 1429 | `reexecute` |
| After live hub swap | `20261203_003255` | 473.30 seconds | 1153 | `draining` |

All four manifests passed integrity checks with zero recorded dropped events and zero recorder failures. Full private audit: `GSVexed/chatgpt-minecraft-testlab` branch `vd-rc25-shield-pallet-postmatch-audit-20261203`, job `47005420026`.

### Riot Shield

Six native rush requests across the two segments were accepted. All six genuine server `RushResult` replies included **50** as cooldown. There were **two `killerstun` outcomes**, **three `charged` outcomes** and **one unknown stop**. The three Charge-to-server-RushStop intervals measured approximately **3.040s, 3.065s and 3.068s**, despite the prior hub displaying a **4.0s** burst target. There is no evidence that extending the local `CHARGE_TIME` actually increases server-accepted burst duration.

In the rc23 segment, the third shield rush started at **t=296.275**, received server `RushStop` at **t=299.142**, and its native `RushVelocity` constraint was not fully observed ending until **t=301.713** (**2.571s** later). Horizontal speed sampled at **0.37 studs/s** inside this post-stop interval. The player took 40 damage at **t=302.961**. This is consistent with the reported "barely moving while still rushing" incident but does **not** prove the local steering alone caused the lock.

**rc25 safety changes:**

- A real server `RushStop` applying to the user's character immediately suspends the extra steering/speed writes. The guard holds until a genuine new `RushResult` acceptance instead of trusting whether the old local `RushVelocity` object still exists.
- A secondary physical-stall guard sees when requested rush velocity is high but **actual avatar speed stays below 3.25 studs/s** for approximately **0.12s**, and yields speed/steering back to native handling for that rush. It does not teleport the survivor, forge a stun or call shield remotes. If native server control itself locks, this may not completely solve the lock.
- Preserve the effective **3-second normal acceleration target** and subtle speed/steering adjustments when a valid, ongoing rush is detected.
- Revert the client-only **4-second burst extension** to the actual native **3-second burst** to avoid desynchronised animation/velocity state; the server is seen ending it at 3 seconds anyway.
- Keep the existing 1.5-second stun-readiness slider marked **experimental**. No server-confirmed sub-3s stun currently exists; server authenticity is still necessary. Do not claim faster stun merely because the UI fills.
- Base server cooldown remains **50 seconds**.

### Auto pallet

In rc24 the first relevant attempt (t=229.182) was native-requested and server-observed:
- Native pallet request: **t=229.182**
- `PalletState="Dropped"`: **t=229.244**, **63 ms**
- 40 HP damage: **t=229.399**, **217 ms**
- Actual stun observation: **t=229.599**, **418 ms**

The pallet dropped **before** the damage, but the killer's hit happened **before** the stun. This is a **stun trade**, not merely a missed input or server rejection. It was initiated using the late `defensive-imminent-attack` decision.

A second rc24 pallet attempt at t=256.495 was **rejected** by the native `PalletDropEvent` at t=256.524; this shows the original one-stud additional search allowance does not guarantee server acceptance.

**rc25 auto-pallet changes:**

- New **committed-attack early prearm** decision when the user is already holding the auto-pallet arm input (left mouse), a killer is **visibly attacking**, approaching with stable observed movement, and the killer's predicted route enters the real pallet footprint while the native drop is in range. This prefers an early drop rather than wait for killer-body contact.
- Keep movement-reversal/feint, attack cue, elevation, trajectory confidence, owner control, and native action availability checks. This does not drop automatically during ordinary walking.
- Refresh native pallet candidate lookup more often during non-urgent motion (50ms instead of 80ms); 60Hz lookup already applies to near threats.
- Keep **SurvivorActions.startPalletDrop(ctx,point)** as the one real native action; it already starts immediately when a decision fires, including the game's own approach/reposition phase. We cannot guarantee that the server will accept a drop before native movement alignment. Do not force a local `PalletState` or send unverified remotes.
- Record closer-to-request killer speed, facing, distance, hit timing estimate and native rejection timing to separate early trades from server denial in future matches.
- The existing up-to-one-stud extra point search is unchanged and still never guarantees extra server-authorised reach.

**Result / caveat:** The new code is designed to make an earlier stun *possible* and prevent local steering writes after a server-end, but offline compilation cannot prove a faster killer stun, a no-trade pallet, or a guaranteed escape from native collision. Testing and signed native receipts remain necessary. Code is game-ID scoped to Violence District only and retains existing Left Ctrl Abysswalker auto-crouch, killer tags, zombie filters, gun/light/parry, generator auras, Right Shift menu and all current config values.

## Manual rollback

The validated rc24 bootstrap remains available. The rc25 branch does not touch FERAL/Jailbreak or unrelated Potassium autoexec. Revert to the previously verified rc24 loader if new collisions or unexpected early pallet drops appear.
