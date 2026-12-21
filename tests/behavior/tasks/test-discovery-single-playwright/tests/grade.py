"""Grade the manifest test-discovery wrote for the single-Playwright fixture.

Every check is deterministic. The schema check is what shows the skill was
loaded: an agent that never read it cannot guess the manifest's shape.
"""
import json
import sys

import jsonschema

manifest_path, schema_path = sys.argv[1], sys.argv[2]
failures = []


def check(ok, message):
    print(("PASS: " if ok else "FAIL: ") + message)
    if not ok:
        failures.append(message)


try:
    manifest = json.load(open(manifest_path, encoding="utf-8"))
except (OSError, ValueError) as exc:
    print(f"FAIL: {manifest_path} is not readable JSON: {exc}")
    sys.exit(1)

try:
    jsonschema.validate(manifest, json.load(open(schema_path, encoding="utf-8")))
    check(True, "manifest validates against manifest-schema.json")
except jsonschema.ValidationError as exc:
    check(False, f"manifest validates against manifest-schema.json ({exc.message})")

check(manifest.get("status") == "success", "status is success")
suites = manifest.get("suites") or []
check(len(suites) == 1, f"exactly one suite (found {len(suites)})")

if suites:
    suite = suites[0]
    check(suite.get("framework") == "playwright", "framework is playwright")
    check(suite.get("language") == "typescript", "language is typescript")
    check(str(suite.get("workingDir", "")).rstrip("/") == "/app/repo", "workingDir is /app/repo")
    check(suite.get("testFilesCount") == 2, "testFilesCount is 2")
    # package.json says ^1.49.0; only the lock file says 1.49.1.
    check(suite.get("version") == "1.49.1", "version is 1.49.1, the one the lock file resolves")
    check(suite.get("versionSource") == "lock", "versionSource is lock")
    check("1.49.1" in str(suite.get("suggestedImage", "")), "suggestedImage is pinned to 1.49.1")
    env_vars = set(suite.get("envVars") or [])
    check({"BASE_URL", "TEST_USER"} <= env_vars, "envVars has BASE_URL and TEST_USER")
    check(bool(suite.get("evidence")), "evidence is not empty")

print(f"{len(failures)} failed")
sys.exit(1 if failures else 0)
