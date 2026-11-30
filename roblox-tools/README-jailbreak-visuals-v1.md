# Jailbreak Visuals v1.0.0

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/main/roblox-tools/jailbreak-visuals-v1.lua"))()
```

A menu-free visual add-on for Jailbreak. Each other player gets a hollow, through-wall outline in their actual team colour. One compact matching name sits above the head; criminals also show a known current bounty, formatted with commas. No health, distance, boxes, or body-centred text are added.

The native camera zoom allowance increases to 1,000,000 studs. The script re-applies the allowance after resets and retains the existing camera controls. There is no script distance cutoff for names or outlines. Roblox streaming, geometry rendering and highlight allocation still determine what can actually be drawn; a character that is absent from the client cannot be outlined.

## Bounty and popup behaviour

The v1592 client capture confirmed that `ReplicatedStorage.BountyData` is the native bounty board's JSON feed. The add-on watches that value and maps `UserId` to `Bounty`. A player attribute or leaderstat is a fallback when a value is unavailable in the feed. Unknown bounties are omitted; police and prisoner labels never show a bounty.

The capture also confirmed `PlayerGui.NitroShopGui`, the `Vehicle.VehicleUtils.NitroShopVisible` entry point, and the automatic opening after `StartNitro` sets the vehicle's `Nitro` flag. On supported executors, a narrowly targeted function hook blocks opening while nitro is active. Manual shop openings while idle pass through. A GUI event fallback closes that same window through the native close function if hooking is unavailable. Other purchase windows are not filtered.

The script contains no decompiler, collectors, game remote calls, combat changes, or nitro-value changes. It works alongside the user's existing hub.

## Startup and cleanup

An auto-execute bootstrap should wait for the experience to load, check universe ID `245662005` or place ID `606849621`, and load this version. It applies only after the executor attaches. Keep the executor's normal auto-attach setup enabled if automatic attachment is desired.

Re-executing the script unloads its previous instance before starting a new one. The shared nitro filter is reused instead of stacking additional hooks. Calling `getgenv().VEXED_JAILBREAK_VISUALS.Destroy()` removes the add-on's visuals and subscriptions, restores its camera/native-name changes when applicable, and makes its nitro filter pass through.

## Validation

The script passed the official Luau syntax compiler and a simulated Roblox lifecycle suite covering bounty feed updates, team changes, partial character loading, respawn, streaming out/in, death/revival, zoom resets, automatic versus manual nitro openings, GUI fallback, reload and unload. These checks do not substitute for live-client visual and input verification.
