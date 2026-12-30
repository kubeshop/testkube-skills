#!/usr/bin/env bash
#
# Checks that a change to any plugin under plugins/ will reach users who already have the plugin.
#
# Agents keep an installed plugin until its version changes, so a change merged
# without a new version never reaches them, and nothing tells them it exists.
#
# What this guards, for each plugin on its own:
#   1. Its version fields are present, X.Y.Z and equal: its three plugin.json files
#      and its Claude and Grok Build marketplace entries. Grok Build's
#      metadata.version moves with testkube-skills.
#   2. When anything in its folder changed, its version is higher than the one at
#      the commit compared with. A plugin that is new there needs no raise.
#   3. It was not removed: users who installed it would not be told.
#
# Usage: bash tests/plugin-version/run.sh [commit to compare with, default origin/main]
#
# It checks the commit at HEAD of the repository in the current directory.
#
# Dependencies: bash, git and python3 (standard library only). No network, no secrets.

set -euo pipefail

python3 -I - "${1:-origin/main}" <<'PY'
import json, re, subprocess, sys

CLAUDE_MARKET = ".claude-plugin/marketplace.json"
GROK_MARKET = ".cursor-plugin/marketplace.json"

def fields(name):
    """Where the plugin's version is written: label -> (file, keys). A ("name",) key picks the list entry."""
    entry = ("plugins", ("name", name), "version")
    found = {f"{CLAUDE_MARKET} ({name} entry)": (CLAUDE_MARKET, entry), f"{GROK_MARKET} ({name} entry)": (GROK_MARKET, entry)}
    if name == "testkube-skills":
        found[f"{GROK_MARKET} (metadata.version)"] = (GROK_MARKET, ("metadata", "version"))
    for tool in ("claude", "codex", "cursor"):
        path = f"plugins/{name}/.{tool}-plugin/plugin.json"
        found[path] = (path, ("version",))
    return found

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

def read(commit, field):
    """The version as a tuple of numbers, or a string saying what is wrong."""
    path, keys = field
    text = git("show", f"{commit}:{path}")
    if text is None:
        return "the file is missing"
    try:
        value = json.loads(text)
    except ValueError:
        return "not valid JSON"
    try:
        for key in keys:
            if isinstance(key, tuple):
                value = next(item for item in value if item[key[0]] == key[1])
            else:
                value = value[key]
    except (KeyError, IndexError, TypeError, StopIteration):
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

def plugins_at(commit):
    out = git(*in_root, "ls-tree", "-d", "-z", "--name-only", commit, "plugins/")
    if out is None:
        say(False, f"cannot list the plugins at {commit}")
        finish()
    return [path.removeprefix("plugins/") for path in out.split("\0") if path]

dirty = git(*in_root, "status", "--porcelain", "-z", "--no-renames", "--untracked-files=all", "--", "plugins", CLAUDE_MARKET, GROK_MARKET)
if dirty is None:
    say(False, "git status failed")
    finish()
if dirty:
    say(False, "commit these first, because only committed changes are checked:" + listing(e[3:] for e in dirty.split("\0") if e))

# Plugin name -> its version, when all of its fields hold the same one.
plugins = plugins_at("HEAD")
current = {}
for name in plugins:
    versions = {label: read("HEAD", field) for label, field in fields(name).items()}
    for label, version in versions.items():
        if isinstance(version, str):
            say(False, f"{label}: {version}")
    valid = {version for version in versions.values() if not isinstance(version, str)}
    if len(valid) > 1:
        say(False, f"{name}: the versions differ; set all {len(versions)} to the same one:"
            + listing(f"{text(v)}  {label}" for label, v in versions.items() if not isinstance(v, str)))
    elif valid and not any(isinstance(v, str) for v in versions.values()):
        say(True, f"all {len(versions)} versions of {name} are {text(*valid)}")
    if len(valid) == 1:
        current[name] = valid.pop()

fork = git("merge-base", base, "HEAD")
if fork is None:
    say(False, f"cannot compare with {base}: it does not exist or shares no history with HEAD")
    finish()
fork = fork.strip()

# Against the fork, so a plugin added to the base after the branch left it is not one.
for name in sorted(set(plugins_at(fork)) - set(plugins)):
    say(False, f"plugins/{name} was removed. Users who installed {name} keep their copy and are never told it is gone.")

at_base = plugins_at(base)
for name in plugins:
    folder = f"plugins/{name}"
    diff = git(*in_root, "diff", "--name-only", "-z", "--no-renames", fork, "HEAD", "--", folder)
    if diff is None:
        say(False, "git diff failed")
        finish()
    changed = [path for path in diff.split("\0") if path]
    if not changed:
        say(True, f"{name} did not change, so it needs no new version")
        continue
    if name not in at_base:
        say(True, f"{name} is new, so it needs no raise")
        continue

    before = [v for v in (read(base, field) for field in fields(name).values()) if not isinstance(v, str)]
    if not before:
        say(False, f"no version can be read at {base} for {name}")
    elif name not in current:
        continue
    elif current[name] > max(before):
        say(True, f"{name} changed and its version went from {text(max(before))} to {text(current[name])}")
    else:
        say(False, f"{name} changed but its version is {text(current[name])}, and the commit compared with ({base}) already has {text(max(before))}."
            " Users who have the plugin would never get these changes:" + listing(changed)
            + f"\n        Raise the version above {text(max(before))} in:" + listing(fields(name)))
finish()
PY
