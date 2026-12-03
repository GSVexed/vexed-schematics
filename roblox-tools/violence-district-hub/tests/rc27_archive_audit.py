#!/usr/bin/env python3
"""Offline rc.26 audit. Read the existing private transfer; emit aggregates only.

Usage: python3 rc27_archive_audit.py --archive TRANSFER --output SUMMARY --self-test
No network, game, executor, raw capture extraction, or private-value logging.
"""
import argparse
import base64
from collections import Counter
from copy import deepcopy
import gzip
import hashlib
import io
import json
import math
from pathlib import Path
import sys
from tempfile import TemporaryDirectory

VERSION, BUILD = "2.0.0-rc.26", "20261203d"
MAX_BYTES = 16 * 1024 * 1024


class AuditError(Exception):
    """Only fixed, non-private error codes may be raised or printed."""


def need(condition, code):
    if not condition:
        raise AuditError(code)


def finite(value):
    return isinstance(value, (int, float)) and not isinstance(value, bool) and math.isfinite(value)


def integer(value):
    return isinstance(value, int) and not isinstance(value, bool) and value >= 0


def rounded(value, places=6):
    return round(value, places) if finite(value) else None


def read_archive(root):
    manifest = json.loads((root / "manifest.json").read_text(encoding="utf-8-sig"))
    need(manifest.get("schema") == "VD_HUB_PRIVATE_TRANSFER_V1", "TRANSFER_SCHEMA")
    capture = manifest["capture"]
    need(manifest.get("compression") == "gzip" and capture.get("schema") == "VD_HUB_DIAG_PICKUP_V1", "CAPTURE_SCHEMA")
    need(integer(capture["bytes"]) and 0 < capture["bytes"] <= MAX_BYTES, "DECODED_SIZE")
    need(isinstance(manifest["parts"], list) and 0 < len(manifest["parts"]) <= 64, "PART_COUNT")
    parts = []
    for index, part in enumerate(manifest["parts"]):
        need(part["name"] == f"part_{index:04d}.b64", "PART_ORDER")
        need(integer(part["bytes"]) and 0 < part["bytes"] <= 196608, "PART_SIZE")
        encoded = (root / part["name"]).read_text().strip()
        need(len(encoded) <= 262144, "BASE64_SIZE")
        raw = base64.b64decode(encoded, validate=True)
        need(len(raw) == part["bytes"], "PART_LENGTH")
        parts.append(raw)
    compressed = b"".join(parts)
    need(len(compressed) == manifest["gzip_bytes"], "GZIP_LENGTH")
    need(hashlib.sha256(compressed).hexdigest() == manifest["gzip_sha256"].lower(), "GZIP_SHA256")
    with gzip.GzipFile(fileobj=io.BytesIO(compressed)) as stream:
        decoded = stream.read(capture["bytes"] + 1)
    need(len(decoded) == capture["bytes"], "DECODED_LENGTH")
    need(hashlib.sha256(decoded).hexdigest() == capture["sha256"].lower(), "DECODED_SHA256")
    records = [json.loads(line) for line in decoded.splitlines() if line.strip()]
    return manifest, records


def split_sessions(manifest, records):
    """Keep each private boundary internally; never serialize its identifier."""
    metadata = manifest["capture"]["sessions"]
    need(len(metadata) == 4, "SESSION_COUNT")
    groups, origins = [], []
    for record in records:
        need(isinstance(record, dict), "RECORD_SCHEMA")
        if record.get("kind") == "diagnostic-session":
            prefix = record.get("prefix")
            need(isinstance(prefix, str) and prefix and prefix not in origins, "SESSION_ORIGIN")
            origins.append(prefix)
            groups.append([])
        else:
            need(bool(groups), "UNSCOPED_RECORD")
            groups[-1].append(record)
    need(len(groups) == len(metadata), "SESSION_BOUNDARIES")
    for origin, rows, meta in zip(origins, groups, metadata):
        need(origin == meta.get("prefix"), "SESSION_ORIGIN")
        need(meta.get("version") == VERSION and meta.get("build") == BUILD, "RC26_VERSION_BUILD")
        need(all(integer(meta.get(key)) for key in ("events", "dropped", "failures")), "SESSION_COUNTERS")
        need(meta["events"] == len(rows) and bool(rows), "SESSION_EVENT_COUNT")
        need(finite(meta["duration"]) and meta["duration"] >= 0, "SESSION_DURATION")
        starts = [row for row in rows if row.get("kind") == "session.start"]
        need(len(starts) == 1 and rows[0] is starts[0], "SESSION_START_BOUNDARY")
        need(starts[0].get("data", {}).get("version") == VERSION
             and starts[0].get("data", {}).get("build") == BUILD, "EVENT_VERSION_BUILD")
        sequence = 0
        for row in rows:
            need(finite(row.get("t")) and 0 <= row["t"] <= meta["duration"] + .1, "SESSION_CLOCK")
            if row.get("data") == []:  # Roblox encodes an empty Lua table as [].
                row["data"] = {}
            need(isinstance(row.get("data"), dict), "EVENT_DATA")
            # Samples can be flushed out of timestamp order and omit seq.
            if "seq" in row:
                need(integer(row["seq"]) and row["seq"] > sequence, "SESSION_SEQUENCE")
                sequence = row["seq"]
            else:
                need(row.get("kind") == "sample", "MISSING_SEQUENCE")
    return list(zip(groups, metadata))


def stop_reason(arguments):
    # rc.26 early-stop discarded `wall`; raw RushStop slot 1 is authoritative
    # for the received reason. Never infer a reason from another argument.
    value = arguments.get("1") if isinstance(arguments, dict) else None
    return value if value in ("killerstun", "wall", "charged") else "unrecognized"


def summarize_session(rows, meta, ordinal):
    events = sorted(rows, key=lambda row: row["t"])
    by_kind = lambda kind: [row for row in events if row["kind"] == kind]
    signals = by_kind("shield.server-signal")
    requests = by_kind("shield.early-rush-request")
    native_stops = [row for row in signals if row["data"].get("name") == "RushStop"]
    results = [row for row in signals if row["data"].get("name") == "RushResult"]
    accepted = [row for row in results if row["data"].get("args", {}).get("1") is True]
    reasons = Counter(stop_reason(row["data"].get("args")) for row in native_stops)
    attempts = []
    for index, request in enumerate(requests):
        end = requests[index + 1]["t"] if index + 1 < len(requests) else meta["duration"] + 1
        within = lambda row: request["t"] <= row["t"] < end
        acks, stops = list(filter(within, accepted)), list(filter(within, native_stops))
        need(len(acks) <= 1 and len(stops) <= 1, "AMBIGUOUS_SHIELD_WINDOW")
        ack, stop = acks[0] if acks else None, stops[0] if stops else None
        cooldown = ack["data"]["args"].get("2") if ack else None
        need(cooldown is None or finite(cooldown) and 0 <= cooldown <= 600, "COOLDOWN_RANGE")
        reason = stop_reason(stop["data"].get("args")) if stop else None
        legacy = [row for row in by_kind("shield.early-stop") if stop and abs(row["t"] - stop["t"]) < .01]
        charges = [row for row in by_kind("shield.early-native-charge")
                   if within(row) and stop and row["t"] <= stop["t"] and row["data"].get("sameSequence") is True]
        burst = stop["t"] - charges[0]["t"] if reason == "charged" and len(charges) == 1 else None
        attempts.append({"ordinal": index + 1, "request_seconds": rounded(request["t"]),
            "accepted": ack is not None, "cooldown_feedback_seconds": rounded(cooldown),
            "stop_reason": reason, "stop_seconds": rounded(stop["t"]) if stop else None,
            "request_to_stop_seconds": rounded(stop["t"] - request["t"]) if stop else None,
            "legacy_wall_normalization_corrected": reason == "wall" and len(legacy) == 1
                and legacy[0]["data"].get("reason") == "unknown",
            "charge_to_stop_receive_seconds": rounded(burst)})
    pallets = []
    for index, request in enumerate(by_kind("pallet.request")):
        token = request["data"].get("id")
        need(isinstance(token, str) and bool(token), "PALLET_ASSOCIATION")
        matching = lambda kind: [row for row in by_kind(kind) if row["data"].get("id") == token and row["t"] >= request["t"]]
        drops, stuns, outcomes = matching("pallet.confirmed-drop"), matching("pallet.observed-stun"), matching("pallet.outcome")
        need(max(len(drops), len(stuns), len(outcomes)) <= 1, "AMBIGUOUS_PALLET")
        outcome = outcomes[0] if outcomes else None
        end = outcome["t"] if outcome else request["t"]
        damage = [row for row in events if request["t"] <= row["t"] <= end
                  and (row["kind"] in ("movement.damage-observed", "character.damage")
                       or row["kind"] == "pallet.damage" and row["data"].get("id") == token)]
        health = request["data"].get("healthAtRequest")
        lower_samples = [row for row in by_kind("sample") if request["t"] <= row["t"] <= end
                         and finite(health) and finite(row["data"].get("health")) and row["data"]["health"] < health]
        latency = lambda group: rounded(group[0]["data"].get("elapsed") * 1000, 4) if group and finite(group[0]["data"].get("elapsed")) else None
        pallets.append({"ordinal": index + 1, "request_seconds": rounded(request["t"]),
            "drop_event_seconds": rounded(drops[0]["t"]) if drops else None,
            "stun_event_seconds": rounded(stuns[0]["t"]) if stuns else None,
            "reported_drop_elapsed_ms": latency(drops), "reported_stun_elapsed_ms": latency(stuns),
            "outcome_window_seconds": rounded(end - request["t"]) if outcome else None,
            "damage_events_in_window": len(damage), "lower_health_samples_in_window": len(lower_samples),
            "no_damage_observed": bool(outcome and outcome["data"].get("outcome") == "stun-no-damage-observed"
                and not damage and not lower_samples), "damage_prevention_proven": False})
    guards = by_kind("shield.server-stop-guard")
    burst_feedback = by_kind("shield.burst-stop-feedback")
    paired_restart = sum(any(abs(end["t"] - start["t"]) < .001 for end in by_kind("shield.rush-ended"))
                         for start in by_kind("shield.rush-observed"))
    return {"ordinal": ordinal, "version": VERSION, "build": BUILD,
        "clock_origin": "independent session recorder creation; no shared cross-session clock",
        "start_event_seconds": rounded(rows[0]["t"]), "duration_seconds": rounded(meta["duration"]),
        "recording_state": meta["state"] if meta["state"] in ("teleport-checkpoint", "draining", "complete") else "other",
        "events": len(rows), "dropped": meta["dropped"], "failures": meta["failures"],
        "shield": {"requests": len(requests), "accepted_server_receipts": len(accepted),
            "stop_reasons": dict(sorted(reasons.items())), "attempts": attempts,
            "server_stop_guards": len(guards), "guards_with_native_constraint_present": sum(row["data"].get("nativeConstraintPresent") is True for row in guards),
            "collision_guards": len(by_kind("shield.collision-guard")),
            "coincident_end_restart_pairs": paired_restart,
            "client_constant_3_to_4_readbacks": sum(row["data"].get("from") == 3 and row["data"].get("to") == 4
                and row["data"].get("readbackVerified") is True for row in by_kind("shield.native-burst-constant")),
            "reported_charge_to_stop_receive_seconds": [rounded(row["data"].get("sinceNativeCharge")) for row in burst_feedback],
            "four_second_server_burst_verified": False, "early_stun_server_success_verified": False,
            "ghost_hit_cause": "unverified" if requests else "not-observed"},
        "pallet": {"requests": len(pallets), "confirmed_drops": len(by_kind("pallet.confirmed-drop")),
            "observed_stuns": len(by_kind("pallet.observed-stun")), "attempts": pallets}}


def audit(root):
    manifest, records = read_archive(root)
    sessions = [summarize_session(rows, meta, i) for i, (rows, meta) in enumerate(split_sessions(manifest, records), 1)]
    # Verify this archived regression baseline, not an invented live rc.27 result.
    need([row["events"] for row in sessions] == [112, 38, 1607, 112], "BASELINE_EVENT_COUNTS")
    need([round(row["duration_seconds"], 2) for row in sessions] == [12.52, 7.92, 594.24, 160.82], "BASELINE_DURATIONS")
    need(all(row["dropped"] == row["failures"] == 0 for row in sessions), "BASELINE_RECORDER_LOSS")
    main = sessions[2]
    shield = main["shield"]
    need(shield["requests"] == shield["accepted_server_receipts"] == 6, "BASELINE_ACCEPTANCE")
    need(shield["stop_reasons"] == {"charged": 1, "killerstun": 3, "wall": 2}, "BASELINE_STOP_REASONS")
    need(all(attempt["cooldown_feedback_seconds"] == 50 for attempt in shield["attempts"]), "BASELINE_COOLDOWN")
    need(sum(attempt["legacy_wall_normalization_corrected"] for attempt in shield["attempts"]) == 2, "BASELINE_WALL_CORRECTION")
    burst = [attempt["charge_to_stop_receive_seconds"] for attempt in shield["attempts"] if attempt["stop_reason"] == "charged"]
    need(len(burst) == 1 and round(burst[0], 3) == 3.147, "BASELINE_BURST")
    pallet = main["pallet"]
    need(pallet["requests"] == pallet["confirmed_drops"] == pallet["observed_stuns"] == 1, "BASELINE_PALLET")
    attempt = pallet["attempts"][0]
    need(round(attempt["reported_drop_elapsed_ms"], 1) == 74.3 and round(attempt["reported_stun_elapsed_ms"]) == 161
         and attempt["no_damage_observed"], "BASELINE_PALLET_OUTCOME")
    need(all(row["shield"]["requests"] == row["pallet"]["requests"] == 0 for row in sessions if row is not main), "BASELINE_SESSION_ISOLATION")
    return {"schema": "VD_RC26_VERIFIED_SUMMARY_V1", "scope": "Archived rc.26 evidence; not rc.27 live acceptance",
        "integrity": {"gzip_sha256_verified": True, "decoded_sha256_verified": True,
            "session_boundaries_verified": True, "version_build_cross_checked": True},
        "sessions": sessions, "totals": {"sessions": len(sessions),
            "events": sum(row["events"] for row in sessions), "dropped": sum(row["dropped"] for row in sessions),
            "failures": sum(row["failures"] for row in sessions),
            "sum_separate_session_durations_seconds": rounded(sum(row["duration_seconds"] for row in sessions))},
        "interpretation": ["All event times retain their own session-local origin; sessions are never stitched into a match.",
            "Stop reasons come from received RushStop slot 1, correcting two legacy unknown-to-wall labels.",
            "Receive-time intervals include client/network timing; a local constant readback does not prove a server timer change.",
            "The fully observed charged stop occurred about 3.147 seconds after native Charge, so four seconds is not verified.",
            "Pallet elapsed fields and event timestamps have different logging overhead; reported 74.3/161 ms values use the elapsed fields.",
            "No damage was observed inside the pallet outcome window; this does not establish a counterfactual damage-prevention guarantee.",
            "Sparse motion samples and absent exact impact geometry cannot establish the ghost-hit cause or post-stop motion causality."]}


def self_test():
    metadata, records = [], []
    for index in range(4):
        boundary = f"synthetic-boundary-{index}"
        metadata.append(dict(prefix=boundary, version=VERSION, build=BUILD, events=1, duration=1, dropped=0, failures=0))
        records.extend([dict(kind="diagnostic-session", prefix=boundary),
            dict(kind="session.start", t=0, seq=1, data=dict(version=VERSION, build=BUILD))])
    manifest = {"capture": {"sessions": metadata}}
    need(len(split_sessions(manifest, records)) == 4, "TEST_SPLIT")
    def rejects(candidate_manifest, candidate_records, expected):
        try:
            split_sessions(candidate_manifest, candidate_records)
        except AuditError as error:
            need(str(error) == expected, "TEST_WRONG_REJECTION")
        else:
            raise AuditError("TEST_ACCEPTED_INVALID")
    wrong = deepcopy(manifest)
    wrong["capture"]["sessions"][1]["version"] = "2.0.0-rc.27"
    rejects(wrong, records, "RC26_VERSION_BUILD")
    wrong = deepcopy(records)
    wrong[3]["data"]["build"] = "different-build"
    rejects(manifest, wrong, "EVENT_VERSION_BUILD")
    rejects(manifest, records[:2] + records[3:], "SESSION_BOUNDARIES")
    wrong = deepcopy(records)
    wrong[2]["prefix"] = wrong[0]["prefix"]
    rejects(manifest, wrong, "SESSION_ORIGIN")
    need(stop_reason({"1": "wall"}) == "wall", "TEST_WALL")
    need(stop_reason({"2": "wall"}) == "unrecognized", "TEST_SLOT")
    need(stop_reason({"1": "private arbitrary string"}) == "unrecognized", "TEST_PRIVACY")
    merged_manifest, merged_records = deepcopy(manifest), deepcopy(records)
    merged_records.insert(2, dict(kind="session.start", t=.5, seq=2, data=dict(version=VERSION, build=BUILD)))
    merged_manifest["capture"]["sessions"][0]["events"] = 2
    rejects(merged_manifest, merged_records, "SESSION_START_BOUNDARY")
    # Synthetic encoding fixture tests checksum failure paths, never live outcomes.
    decoded = ("\n".join(json.dumps(row) for row in records) + "\n").encode()
    compressed = gzip.compress(decoded, mtime=0)
    transfer = dict(schema="VD_HUB_PRIVATE_TRANSFER_V1", compression="gzip",
        gzip_bytes=len(compressed), gzip_sha256=hashlib.sha256(compressed).hexdigest(),
        parts=[dict(name="part_0000.b64", bytes=len(compressed))],
        capture=dict(schema="VD_HUB_DIAG_PICKUP_V1", bytes=len(decoded),
            sha256=hashlib.sha256(decoded).hexdigest(), sessions=metadata))
    with TemporaryDirectory(prefix="vd-offline-audit-test-") as directory:
        root = Path(directory)
        (root / "part_0000.b64").write_text(base64.b64encode(compressed).decode())
        def write_manifest(value):
            (root / "manifest.json").write_text(json.dumps(value))
        write_manifest(transfer)
        verified, restored = read_archive(root)
        need(restored == records and len(split_sessions(verified, restored)) == 4, "TEST_ENCODING")
        for field, expected in (("gzip_sha256", "GZIP_SHA256"), ("sha256", "DECODED_SHA256")):
            broken = deepcopy(transfer)
            (broken["capture"] if field == "sha256" else broken)[field] = "0" * 64
            write_manifest(broken)
            try:
                read_archive(root)
            except AuditError as error:
                need(str(error) == expected, "TEST_DIGEST_REJECTION")
            else:
                raise AuditError("TEST_ACCEPTED_BAD_DIGEST")
    print("VD_RC27_ARCHIVE_AUDITOR_SELF_TEST=PASS_12")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--archive", type=Path)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    try:
        if args.self_test:
            self_test()
        if args.archive:
            report = audit(args.archive)
            text = json.dumps(report, indent=2, sort_keys=True, allow_nan=False) + "\n"
            if args.output:
                args.output.parent.mkdir(parents=True, exist_ok=True)
                args.output.write_text(text, encoding="utf-8")
            else:
                print(text, end="")
            print("VD_RC26_ARCHIVE_AUDIT=PASS")
        elif not args.self_test:
            raise AuditError("ARCHIVE_REQUIRED")
    except AuditError as error:
        print("VD_RC26_ARCHIVE_AUDIT=FAIL_" + str(error), file=sys.stderr)
        return 1
    except Exception:  # Never print an exception containing private input/path data.
        print("VD_RC26_ARCHIVE_AUDIT=FAIL_INPUT_SCHEMA_OR_ENCODING", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
