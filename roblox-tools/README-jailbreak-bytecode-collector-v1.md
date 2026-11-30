# Jailbreak bytecode collector v1.0.0

Run manually in a live Jailbreak session using Potassium:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/main/roblox-tools/jailbreak-bytecode-collector-v1.lua"))()
```

The collector starts immediately. It has no menu and does not install an auto-execute script. Keep playing in the same server until Potassium's console prints the completion message.

The output is one `JAILBREAK_BYTECODE_v<place-version>_<date>_<run>.jsonl` file in Potassium's **workspace** folder. Upload that file to the conversation for offline bytecode inspection. The collector does not transmit the export anywhere.

## Captured data

- Readable, replicated LocalScripts, ModuleScripts, and scripts with a client RunContext, with their paths and exact bytecode encoded as Base64.
- Team names and colours, currently available player character structure, existing character highlights and name tags, camera settings, and streaming settings.
- Capture version, checksums, failures, and explicit completion or partial status.

Discovery combines available script inventory APIs with a bounded traversal of the local player's script and UI containers, replicated services, and Workspace. Camera, team, character, render, and vehicle paths receive priority. CoreGui and detached executor scripts are outside the collection roots.

There are no in-game decompiler calls, Source reads, game module execution, gameplay input changes, camera changes, hooks, or game remote calls. Server-only code is unavailable to this collector.

## Limits and interpretation

The run uses a cooperative 45-second budget, including discovery, with at most 2,000 candidates, 2 MiB per program and 24 MiB of unique bytecode. An individual executor API call can take longer than the remaining budget. Work already exported remains in the file if a later step fails. Unrecognised bytecode headers are preserved for offline investigation.

Byte-identical programs share one stored copy; script records reference its ID. A checksum narrows duplicate candidates, followed by an exact byte comparison. Paths are retained separately even when they resolve to identical bytecode.

Raw bytecode is an input to offline analysis, not a guarantee of complete source reconstruction. Offline tooling must support the captured bytecode version. Streaming and client replication can also limit which scripts and character models are present.

The JSONL begins with a header and visual metadata. Each `program` record contains Base64 data, byte length and Adler-32 checksum; `script` records reference programs or report individual failures. The final `summary` reports the outcome. `bounded_partial` indicates a discovery, time or candidate limit; inspect script failures for size and access limits.
