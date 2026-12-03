#!/usr/bin/env python3
"""Fail-closed promotion gate for the ECLIPSE 3.1 Astra research checkpoint.

A successful execution means the gate was evaluated; it does NOT imply the
candidate passed. This research branch cannot authorize a production IPA. Self-reported
metrics and source tokens are preliminary checks, not runtime evidence.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import sys
from typing import Any


ROOT = Path(__file__).resolve().parents[1]
MANIFEST_PATH = ROOT / "ECLIPSE-3.1-Astra" / "MANIFEST.json"
REQUIRED = {
    "holdout_auc": 0.75,
    "arena_score": 0.60,
    # 100 color-swapped pairs = at least 200 actual games.
    "arena_games": 200,
}
WEIGHTS = {
    "weights": "ECLIPSE-3.1-Astra/astra-3.1-600trees-25f.txt",
    "compiled": "ECLIPSE-3.1-Astra/astra-3.1-600trees-25f.inc",
}


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def _read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def evaluate(root: Path, owner_approved: bool = False) -> dict[str, Any]:
    manifest_path = root / "ECLIPSE-3.1-Astra" / "MANIFEST.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    checks: list[dict[str, Any]] = []

    def record(name: str, passed: bool, observed: Any, requirement: str) -> None:
        checks.append({
            "name": name,
            "passed": bool(passed),
            "observed": observed,
            "required": requirement,
        })

    metrics = manifest.get("metrics", {})
    auc = float(metrics.get("holdout_auc", 0.0))
    arena = metrics.get("arena_vs_handcrafted", {})
    arena_score = float(arena.get("score", 0.0))
    arena_games = int(arena.get("games", 0))
    record("holdout_auc", auc >= REQUIRED["holdout_auc"], auc,
           f">= {REQUIRED['holdout_auc']}")
    record("arena_score", arena_score >= REQUIRED["arena_score"], arena_score,
           f">= {REQUIRED['arena_score']}")
    record("arena_games", arena_games >= REQUIRED["arena_games"], arena_games,
           f">= {REQUIRED['arena_games']} games (100 color-swapped pairs)")

    for key, relative in WEIGHTS.items():
        expected = str(manifest.get(key, {}).get("sha256", "")).lower()
        path = root / relative
        actual = sha256(path) if path.is_file() else ""
        record(f"{key}_sha256", bool(expected) and actual == expected,
               actual or "MISSING", f"match MANIFEST.json SHA-256 {expected or '(missing)'}")

    # The research manifest cannot self-attest that the app uses this model.
    # These flags and source tokens are preliminary only; independent execution is mandatory.
    binding_claim = manifest.get("production_binding", {}).get("verified") is True
    project = _read(root / "project.yml")
    search_cpp = _read(root / "Engine" / "src" / "search.cpp")
    c_api = _read(root / "Engine" / "src" / "eclipse_c_api.cpp")
    project_wired = "ECLIPSE-3.1-Astra" in project
    search_wired = 'value_eval.hpp' in search_cpp and "value_eval(" in search_cpp
    api_wired = "eg_select_eclipse31_model" in c_api
    runtime_wired = binding_claim and project_wired and search_wired and api_wired
    record(
        "runtime_binding",
        runtime_wired,
        {
            "manifest_verified": binding_claim,
            "project_includes_candidate": project_wired,
            "search_calls_candidate": search_wired,
            "c_api_exposes_candidate_selection": api_wired,
        },
        "manifest evidence + Xcode project + active search call + explicit C ABI selection",
    )

    production = manifest.get("production_promotion", {})
    authorized = owner_approved and production.get("authorized") is True
    record(
        "owner_authorization",
        authorized,
        {
            "workflow_dispatch_approval": owner_approved,
            "manifest_authorized": production.get("authorized") is True,
        },
        "explicit workflow-dispatch approval and authorized manifest record",
    )

    # No independent compiled runtime/paired-replay verifier for 3.1 exists yet.
    # Do not let a manifest boolean, source comment, or dispatch checkbox turn
    # these preliminary checks into a release. Remove this hold only in a
    # separately reviewed change with executable evidence.
    record("independent_promotion_evidence", False, "NOT IMPLEMENTED",
           "independent exact-checkpoint runtime, tactical, paired-replay and owner review")
    blockers = [item for item in checks if not item["passed"]]
    return {
        "status": "PASS" if not blockers else "BLOCKED",
        "promotion_ready": not blockers,
        "checks": checks,
        "blockers": [item["name"] for item in blockers],
        "policy": {
            "holdout_auc_min": REQUIRED["holdout_auc"],
            "arena_score_min": REQUIRED["arena_score"],
            "arena_games_min": REQUIRED["arena_games"],
            "requires_runtime_binding": True,
            "requires_owner_authorization": True,
            "independent_verifier_available": False,
        },
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--owner-approved",
        choices=("true", "false"),
        default="false",
        help="Set true only from an explicitly approved workflow_dispatch.",
    )
    parser.add_argument(
        "--github-output",
        type=Path,
        help="Optional GitHub Actions output file.",
    )
    args = parser.parse_args()

    result = evaluate(ROOT, owner_approved=args.owner_approved == "true")
    print(json.dumps(result, ensure_ascii=False, indent=2))
    if args.github_output:
        with args.github_output.open("a", encoding="utf-8") as output:
            output.write(f"promotion_ready={'true' if result['promotion_ready'] else 'false'}\n")
            output.write(f"promotion_status={result['status']}\n")
    # A BLOCKED result is an expected, successful gate evaluation. The
    # downstream IPA job is skipped by its promotion_ready output.
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (OSError, KeyError, TypeError, ValueError, json.JSONDecodeError) as exc:
        print(f"PROMOTION GATE ERROR: {exc}", file=sys.stderr)
        raise SystemExit(2)
