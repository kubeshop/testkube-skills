#!/usr/bin/env bash
#
# Checks that a plugin change will reach users who already have the plugin.
#
# Agents keep an installed plugin until its version changes, so a change merged
# without a new version never reaches them, and nothing tells them it exists.
#
# What this guards:
#   1. The six version fields are present, X.Y.Z and equal.
#   2. When anything under plugins/testkube-skills/ changed, the version is higher
#      than the one at the commit compared with.
#
# Usage: bash tests/plugin-version/run.sh [commit to compare with, default origin/main]
#
# It checks the commit at HEAD of the repository in the current directory.
#
# Dependencies: bash, git and python3 (standard library only). No network, no secrets.

set -euo pipefail

python3 -I - "${1:-origin/main}" <<'PY'
import json, re, subprocess, sys

PLUGIN = "plugins/testkube-skills"
FIELDS = {
    ".claude-plugin/marketplace.json": ("plugins", 0, "version"),
    ".cursor-plugin/marketplace.json": ("metadata", "version"),
    f"{PLUGIN}/plugin.json": ("version",),
    f"{PLUGIN}/.claude-plugin/plugin.json": ("version",),
    f"{PLUGIN}/.codex-plugin/plugin.json": ("version",),
    f"{PLUGIN}/.cursor-plugin/plugin.json": ("version",),
}
sys.stdout.reconfigure(encoding="utf-8")
failed = 0

def say(ok, msg):
    global failed
    failed += not ok
    print(("  PASS: " if ok else "  FAIL: ") + msg)

def finish():
    print(f"\n{failed} failed")
    sys.exit(1 if failed else 0)

def git(*args):
    r = subprocess.run(["git", *args], capture_output=True)
    return r.stdout.decode("utf-8", "replace") if r.returncode == 0 else None

def listing(items):
    return "".join(f"\n          {item}" for item in items)

def read(commit, path):
    """The version as a tuple of numbers, or a string saying what is wrong."""
    text = git("show", f"{commit}:{path}")
    if text is None:
        return "the file is missing"
    try:
        value = json.loads(text)
    except ValueError:
        return "not valid JSON"
    try:
        for key in FIELDS[path]:
            value = value[key]
    except (KeyError, IndexError, TypeError):
        return "no version"
    if not isinstance(value, str) or not re.fullmatch(r"(0|[1-9][0-9]*)(\.(0|[1-9][0-9]*)){2}", value):
        return f"version {value!r} is not X.Y.Z"
    return tuple(int(n) for n in value.split("."))

def text(version):
    return ".".join(map(str, version))

base = sys.argv[1]
print(f"== plugin version, compared with {base} ==")

root = git("rev-parse", "--show-toplevel")
if root is None:
    say(False, "not in a Git repository")
    finish()
in_root = ("-C", root.rstrip("\n"))

dirty = git(*in_root, "status", "--porcelain", "-z", "--no-renames", "--untracked-files=all", "--", PLUGIN, *FIELDS)
if dirty is None:
    say(False, "git status failed")
    finish()
if dirty:
    say(False, "commit these first, because only committed changes are checked:" + listing(e[3:] for e in dirty.split("\0") if e))

versions = {path: read("HEAD", path) for path in FIELDS}
for path, version in versions.items():
    if isinstance(version, str):
        say(False, f"{path}: {version}")
valid = {version for version in versions.values() if not isinstance(version, str)}
if len(valid) > 1:
    say(False, "the versions differ; set all six to the same one:"
        + listing(f"{text(v)}  {path}" for path, v in versions.items() if not isinstance(v, str)))
elif not failed:
    say(True, f"all six versions are {text(*valid)}")

fork = git("merge-base", base, "HEAD")
if fork is None:
    say(False, f"cannot compare with {base}: it does not exist or shares no history with HEAD")
    finish()

diff = git(*in_root, "diff", "--name-only", "-z", "--no-renames", fork.strip(), "HEAD", "--", PLUGIN)
if diff is None:
    say(False, "git diff failed")
    finish()
changed = [path for path in diff.split("\0") if path]
if not changed:
    say(True, "the plugin did not change, so it needs no new version")
    finish()

before = [v for v in (read(base, path) for path in FIELDS) if not isinstance(v, str)]
if not before:
    say(False, f"no version can be read at {base}")
elif len(valid) == 1 and max(valid) > max(before):
    say(True, f"the plugin changed and its version went from {text(max(before))} to {text(*valid)}")
elif len(valid) == 1:
    say(False, f"the plugin changed but its version is {text(*valid)}, and the commit compared with ({base}) already has {text(max(before))}."
        " Users who have the plugin would never get these changes:" + listing(changed)
        + f"\n        Raise the version above {text(max(before))} in:" + listing(FIELDS))
finish()
PY
