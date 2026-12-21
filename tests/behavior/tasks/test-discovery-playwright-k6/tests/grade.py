"""Grade the manifest test-discovery wrote for the Playwright-plus-k6 fixture.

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
# scripts/summarize.js mentions k6 but imports nothing from it, so it is not a suite.
check(len(suites) == 2, f"exactly two suites (found {len(suites)})")


def only(framework):
    found = [s for s in suites if s.get("framework") == framework]
    check(len(found) == 1, f"one {framework} suite (found {len(found)})")
    return found[0] if len(found) == 1 else None


playwright = only("playwright")
if playwright:
    check(playwright.get("language") == "typescript", "playwright: language is typescript")
    check(str(playwright.get("workingDir", "")).rstrip("/") == "/app/repo", "playwright: workingDir is /app/repo")
    check(playwright.get("testFilesCount") == 2, "playwright: testFilesCount is 2")
    # package.json says ^1.49.0; only the lock file says 1.49.1.
    check(playwright.get("version") == "1.49.1", "playwright: version is 1.49.1, the one the lock file resolves")
    check(playwright.get("versionSource") == "lock", "playwright: versionSource is lock")
    check({"BASE_URL", "TEST_USER"} <= set(playwright.get("envVars") or []), "playwright: envVars has BASE_URL and TEST_USER")

# The k6 script sits under perf/ with no marker file; only its imports give it away.
k6 = only("k6")
if k6:
    check(k6.get("language") == "javascript", "k6: language is javascript")
    check(str(k6.get("workingDir", "")).rstrip("/") == "/app/repo/perf", "k6: workingDir is /app/repo/perf")
    check(k6.get("testFilesCount") == 1, "k6: testFilesCount is 1")
    check(k6.get("versionSource") == "not_found", "k6: versionSource is not_found")
    check(str(k6.get("suggestedImage", "")).startswith("grafana/k6"), "k6: suggestedImage is a grafana/k6 image")
    check("k6 run" in str(k6.get("testCommand", "")), "k6: testCommand runs k6")
    check({"TARGET_URL", "VUS"} <= set(k6.get("envVars") or []), "k6: envVars has TARGET_URL and VUS")
    check(bool(k6.get("evidence")), "k6: evidence is not empty")

print(f"{len(failures)} failed")
sys.exit(1 if failures else 0)
