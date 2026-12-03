# Violence District Hub 2.0.0-rc.30 — Riot Shield reliability / no Q

The failed hold-Q Adaptive Evade feature is removed from the runtime, inputs, UI, configuration and bundled module. Native controls are left in place. rc.29 compact UI and working assistance remain.

## Riot Shield
- Native server receipt still governs actual stun, cooldown and end-of-rush. Previous matched `killerstun` receipts establish three genuine stuns; a claimed **1.5s server stun remains unverified**, as does 4s charged extension.
- When enabled, manual shield steering performs a bounded obstacle lookahead before adding local velocity correction. It ceases extra writes at an approaching wall, on physical stall and immediately after matched `RushStop`.
- If the old attempt's **same** server-stopped LinearVelocity still exists after 0.65s, the client removes that stale native constraint after allowing the exact stop closure to run. New attempts and coast constraints are never affected.
- Post-stop carry tracking now observes possible survivor release after **every** matched stop, not only `killerstun`; reports explicitly distinguish stun receipt from *correlated* carry-state transition. Sub-3s candidate is a time estimate, not server timestamp proof.
- New post-stop crawling recovery: tracks the exact rush `RushVelocity` independently of optional steering, so a missed steering observation cannot leave a known server-stopped constraint untouched. If movement remains unusually slow after a confirmed stop and native velocity has cleared, the hub records WalkSpeed, physical velocity, survivor lock flags and movement intention. It may request **one** speed restoration through the original survivor controller only when its own lock/debuff checks are clear (not while crouched, rooted, healing, hooked, slowed, acting or in another rush).
- The independent observation and slow-motion recovery are not claimed as a universal cure for stuck native animations. They specifically address the reported post-shield crawling symptom without overriding legitimate combat debuffs.
- Body-based rescue guidance warns against arriving before the native three-second reference.
- Local-only timer modifications are OFF by default on the one-time schema-6 migration; selected seconds remain saved for optional explicit experiments. The compact Shield page prominently distinguishes local targets, native stops, genuine stuns, and observed carry drops.

## Verification
Official pinned Luau compilation, deterministic mounted wall/stall/stale-object/carry-outcome tests, UI/settings migration tests and complete-bundle integration gate publication. No new server-accepted early stun can be claimed without real evidence. rc.29 checksum-verified VD-only loader is rollback; unrelated FERAL and Jailbreak are out of scope.

Live follow-up: the reported case involved being unable to run and moving slowly as if a shield animation remained active. The new post-stop checks distinguish lingering velocity, native WalkSpeed restriction, and action flags; the simulated cases validate safety but cannot certify that every animation lock in a live session is resolved.
