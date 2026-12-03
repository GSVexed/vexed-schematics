# Violence District Hub 2.0.0-rc.36 — Close-threat pallet response and teammate aura reliability

This release builds on the fully published rc.35 timing release without altering its Riot Shield timing, native steering, Q pursuit, auto-parry, menu or saved configuration.

## Recorded rc.34 missed pallet

A newly retrieved already-recorded match from December 3 contained an actual missed intervention at approximately **221.60 seconds**: the player took **80 damage**, their held-LMB pallet was armed, the killer was **3.00 studs** away, and the latest recorded predictor returned **feint-reversal**. No native pallet request was made. Another event in the same match did confirm a successful pallet request, drop 73 ms later and stun 163 ms later, so the bug was a decision veto rather than an always-broken request method.

## Fix

The anti-baiting rule remains intact for ordinary distances and uncommitted movement, but an already-armed player can request a **last-chance defensive block** when the killer is within 4.25 studs, on the same level, facing/attacking, and there is a reachable native drop side no more than 4 studs from the player. The threat must meet bounded movement-confidence and timing requirements and stay within a small pallet neighborhood. The original native action, obstruction checks, server acceptance, request ownership and rejection limits remain authoritative. A defensive block is not a guaranteed stun or hit prevention.

## Teammate outline

Player characters are periodically reconciled with the actual Player.Character reference. This repairs the case where CharacterAdded fires before Workspace parenting or a character briefly leaves and returns to Workspace. During an active match, a current living player's **missing Team value** can retain their last valid survivor/killer classification for up to 1.2 seconds. Explicit Lobby/team changes, death, escape, character replacement and disabled settings remain authoritative. Player-priority, hollow outlines and existing zombie ownership rules are unchanged.

The reporter saw a teammate outline disappear intermittently. Existing diagnostic events do not include per-player visibility transitions, so this addresses verified code-level failure paths rather than claiming the exact disappearance was reproduced.

## Regression coverage

The latest match recorder yielded four existing owned rc.34 diagnostic sessions, no dropped event records and no recorder failures. The specific 3-stud hit and feint-veto are verified evidence; live rc.36 outcomes are not yet proven. The expanded pallet tests reject distant, sideways, slow, uncertain and non-facing situations while allowing the recorded emergency category. Visual fixture checks ensure late registry recovery, brief team gaps and immediate explicit Lobby hiding.

The full release gate uses official pinned Luau and retains the rc.35 shield timing, rc.34 pallet/shield and complete hub suites. The immutable loader verifies a pinned SHA-256 before execution, and the future-join installer retains an rc.35 rollback.
