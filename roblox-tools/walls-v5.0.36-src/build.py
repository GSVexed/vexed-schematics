#!/usr/bin/env python3
"""Rebuild the exact Luau monolith from Walls' maintained source fragments."""
import argparse
import hashlib
import json
from pathlib import Path


def build(root: Path) -> bytes:
    manifest = json.loads((root / "manifest.json").read_text(encoding="utf-8"))
    if manifest["schema"] != 1:
        raise ValueError("Unsupported Walls source manifest")
    parts = manifest["parts"]
    chunks = []
    for entry in parts:
        name = entry["name"]
        if "/" in name or "\\" in name or not name.endswith(".lua"):
            raise ValueError(f"Invalid module path: {name}")
        data = (root / name).read_bytes()
        if len(data) != entry["bytes"]:
            raise ValueError(f"{name}: expected {entry['bytes']} bytes; got {len(data)}")
        chunks.append(data)
    output = b"".join(chunks)
    actual_blob = hashlib.sha1(
        b"blob " + str(len(output)).encode("ascii") + b"\0" + output
    ).hexdigest()
    if len(output) != manifest["output_bytes"]:
        raise ValueError(f"Size mismatch: got {len(output)}")
    if actual_blob != manifest["output_git_blob_sha1"]:
        raise ValueError(f"Source drift: expected {manifest['output_git_blob_sha1']}; got {actual_blob}")
    return output


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, help="Write the reconstructed Lua file")
    parser.add_argument("--check", action="store_true", help="Only verify the output bytes")
    args = parser.parse_args()
    if not args.check and args.output is None:
        parser.error("Provide --output FILE or --check")
    source_root = Path(__file__).resolve().parent
    result = build(source_root)
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_bytes(result)
    print(f"WALLS_SOURCE|PASS|bytes={len(result)}|source={source_root.name}")


if __name__ == "__main__":
    main()
