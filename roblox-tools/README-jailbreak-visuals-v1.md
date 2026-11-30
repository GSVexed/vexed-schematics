# Jailbreak Visuals v1.1.2

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/main/roblox-tools/jailbreak-visuals-v1.lua"))()
```

A menu-free visual add-on for Jailbreak. Each other player gets a hollow, through-wall outline in their actual team colour. One compact matching name sits above the head; criminals also show a known current bounty, formatted with commas. The labels are non-interactive BillboardGuis attached to character parts, rather than PlayerGui overlays, so other hubs' GUI input checks do not encounter the add-on's labels. No health, distance, boxes, or body-centred text are added.

The native camera zoom allowance uses the supported maximum (100,000 studs in the current client). The setter remembers the accepted engine limit and ignores its own property-change signals, preventing a clamp from generating endless deferred updates. The script re-applies the allowance after resets and retains the existing camera controls. There is no script distance cutoff for names or outlines. Roblox streaming, geometry rendering and highlight allocation still determine what can actually be drawn; a character that is absent from the client cannot be outlined.

## Bounty and popup behaviour

The v1592 client capture confirmed that `ReplicatedStorage.BountyData` is the native bounty board's JSON feed. The add-on watches that value and maps `UserId` to `Bounty`. A player attribute or leaderstat is a fallback when a value is unavailable in the feed. Unknown bounties are omitted; police and prisoner labels never show a bounty.

The capture also confirmed `PlayerGui.NitroShopGui`, the `Vehicle.VehicleUtils.NitroShopVisible` entry point, and the automatic opening after `StartNitro` sets the vehicle's `Nitro` flag. Version 1.1.0 does not install function hooks. It watches only the exact nitro shop ScreenGui and dismisses boost-triggered openings through that window's own close button, with its existing close API as a fallback. Manual shop openings while idle remain available. It never resizes or subscribes to Kali's window. When replacing version 1.0.0, it deactivates the add-on's old hook and restores the pre-hook function only when the current hook can be identified as its own.

The script contains no decompiler, collectors, game remote calls, combat changes, or nitro-value changes. It works alongside the user's existing hub.

## Startup and cleanup

An auto-execute bootstrap should wait for the experience to load, check universe ID `245662005` or place ID `606849621`, and load this version. It applies only after the executor attaches. Keep the executor's normal auto-attach setup enabled if automatic attachment is desired.

Re-executing the script unloads its previous instance before starting a new one. The nitro observer is disconnected before its replacement starts. Calling `getgenv().VEXED_JAILBREAK_VISUALS.Destroy()` removes the add-on's visuals and subscriptions, restores its camera/native-name changes when applicable, and removes its nitro observer.

## Validation

The script passed the official Luau syntax compiler and a simulated Roblox lifecycle suite covering bounty feed updates, team changes, partial character loading, respawn, streaming out/in, death/revival, zoom resets, automatic versus manual nitro openings, GUI fallback, legacy-hook cleanup, preservation of unrelated window resizing, reload and unload. These checks do not substitute for live-client visual and input verification.
