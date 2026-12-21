#!/usr/bin/env python3
"""Write a JUnit XML report for a Harbor job, so Testkube can show its results.

Usage: junit.py <job-dir> <output.xml>

Each trial folder in the job becomes one test suite:

- a `reward` test case, which fails when the reward is below 1 and errors when
  the trial raised an exception (the agent could not start, timed out, ...);
- one test case per `PASS: ...` or `FAIL: ...` line the task's verifier printed
  (`<trial>/verifier/test-stdout.txt`).

Standard library only.
"""

import json
import sys
import xml.etree.ElementTree as ET
from datetime import datetime
from pathlib import Path


def seconds(result):
    try:
        start = datetime.fromisoformat(result["started_at"].replace("Z", "+00:00"))
        end = datetime.fromisoformat(result["finished_at"].replace("Z", "+00:00"))
        return max((end - start).total_seconds(), 0.0)
    except (KeyError, TypeError, ValueError, AttributeError):
        return 0.0


def suite_for(trial_dir, result):
    task = (result.get("task_name") or trial_dir.name).split("/")[-1]
    agent = result.get("agent_info") or {}
    model = (agent.get("model_info") or {}).get("name")
    classname = ".".join(p for p in (task, agent.get("name"), model) if p)
    took = seconds(result)

    suite = ET.Element("testsuite", name=result.get("trial_name") or trial_dir.name)
    if result.get("started_at"):
        suite.set("timestamp", result["started_at"])

    # The trial as a whole.
    reward = ((result.get("verifier_result") or {}).get("rewards") or {}).get("reward")
    exc = result.get("exception_info")
    case = ET.SubElement(suite, "testcase", classname=classname, name="reward", time=f"{took:.3f}")
    if exc:
        error = ET.SubElement(
            case,
            "error",
            type=str(exc.get("exception_type") or "Exception"),
            message=str(exc.get("exception_message") or "")[:500],
        )
        error.text = str(exc.get("exception_traceback") or "")
    elif reward is None or reward < 1:
        ET.SubElement(case, "failure", message=f"reward is {reward}, expected 1")

    # The verifier's own checks.
    stdout = trial_dir / "verifier" / "test-stdout.txt"
    if stdout.is_file():
        for line in stdout.read_text(errors="replace").splitlines():
            verdict, _, text = line.partition(": ")
            if verdict not in ("PASS", "FAIL") or not text:
                continue
            check = ET.SubElement(suite, "testcase", classname=classname, name=text, time="0")
            if verdict == "FAIL":
                ET.SubElement(check, "failure", message=text)

    cases = suite.findall("testcase")
    suite.set("tests", str(len(cases)))
    suite.set("failures", str(sum(1 for c in cases if c.find("failure") is not None)))
    suite.set("errors", str(sum(1 for c in cases if c.find("error") is not None)))
    suite.set("time", f"{took:.3f}")
    return suite


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    job_dir, out = Path(sys.argv[1]), Path(sys.argv[2])

    root = ET.Element("testsuites", name=f"harbor-{job_dir.name}")
    for result_file in sorted(job_dir.glob("*/result.json")):
        root.append(suite_for(result_file.parent, json.loads(result_file.read_text())))

    for attr in ("tests", "failures", "errors"):
        root.set(attr, str(sum(int(s.get(attr)) for s in root)))
    root.set("time", f"{sum(float(s.get('time')) for s in root):.3f}")

    out.parent.mkdir(parents=True, exist_ok=True)
    ET.indent(root)
    ET.ElementTree(root).write(out, encoding="utf-8", xml_declaration=True)
    print(f"JUnit report: {out} ({root.get('tests')} tests, {root.get('failures')} failures, {root.get('errors')} errors)")


if __name__ == "__main__":
    main()
