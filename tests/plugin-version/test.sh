#!/usr/bin/env bash
#
# Tests for run.sh, each in a throwaway Git repository.
#
# Dependencies: bash, git and python3 (standard library only). No network, no secrets.

set -euo pipefail

CHECK="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.com
export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.com

PLUGIN=plugins/testkube-skills
SKILL=$PLUGIN/skills/demo/SKILL.md
CLAUDE_MARKET=.claude-plugin/marketplace.json
CURSOR_MARKET=.cursor-plugin/marketplace.json
CODEX=$PLUGIN/.codex-plugin/plugin.json
ROOT_MANIFEST=$PLUGIN/plugin.json

pass=0; fail=0
ok()   { echo "  PASS: $1"; pass=$((pass+1)); }
bad()  { echo "  FAIL: $1"; fail=$((fail+1)); }

set_version() {
  local tool
  for tool in claude codex cursor; do
    printf '{"name": "testkube-skills", "version": "%s"}\n' "$1" > "$PLUGIN/.$tool-plugin/plugin.json"
  done
  printf '{"name": "testkube-skills", "version": "%s"}\n' "$1" > "$ROOT_MANIFEST"
  printf '{"plugins": [{"name": "testkube-skills", "version": "%s"}]}\n' "$1" > "$CLAUDE_MARKET"
  printf '{"metadata": {"version": "%s"}, "plugins": [{"name": "testkube-skills"}]}\n' "$1" > "$CURSOR_MARKET"
}

commit() { git add -A; git commit -qm "$1"; }

# A repository whose main holds version $1, with a branch checked out from it.
repo() {
  local dir
  dir="$(mktemp -d "$TMP/repo.XXXXXX")"
  cd "$dir"
  git init -q -b main
  mkdir -p .claude-plugin .cursor-plugin "$PLUGIN"/{.claude-plugin,.codex-plugin,.cursor-plugin,skills/demo}
  echo one > "$SKILL"
  echo one > README.md
  set_version "$1"
  commit base
  git switch -qc change
}

# expect <pass|fail> <name> <base, or "" for the default> [text the output must contain]...
expect() {
  local want="$1" name="$2" base="$3" out got=pass text
  shift 3
  out="$(bash "$CHECK" ${base:+"$base"} 2>&1)" || got=fail
  if [ "$got" != "$want" ]; then
    bad "$name: expected $want, got $got"
    printf '%s\n' "$out" | sed 's/^/      /'
    return
  fi
  for text in "$@"; do
    if [[ "$out" != *"$text"* ]]; then
      bad "$name: the output does not mention '$text'"
      printf '%s\n' "$out" | sed 's/^/      /'
      return
    fi
  done
  ok "$name"
}

repo 1.0.1; echo two > "$SKILL"; set_version 1.0.2; commit change
expect pass "plugin change with a higher version" main

repo 1.0.1; echo two > "$SKILL"; commit change
expect fail "plugin change with the same version" main "$SKILL" 1.0.1

repo 1.0.1; echo two > README.md; commit change
expect pass "change outside the plugin" main

repo 1.0.1; git rm -q "$SKILL"; commit change
expect fail "deleted plugin file" main "$SKILL"

repo 1.0.1; git mv "$SKILL" "$PLUGIN/skills/demo/OTHER.md"; commit change
expect fail "renamed plugin file" main "$SKILL"

repo 1.0.1; git mv "$SKILL" MOVED.md; commit change
expect fail "file moved out of the plugin" main "$SKILL"

repo 1.0.1; echo two > "$PLUGIN/skills/demo/é.md"; commit change
expect fail "plugin file with a non-ASCII name" main "é.md"

repo 1.0.1; set_version 1.0.2
printf '{"version": "1.0.1"}\n' > "$CODEX"; commit change
expect fail "one version left behind" main "the versions differ" "1.0.1  $CODEX"

repo 1.0.1; set_version 1.0.2
printf '{"version": "1.0.1"}\n' > "$ROOT_MANIFEST"; commit change
expect fail "root manifest left behind" main "the versions differ" "1.0.1  $ROOT_MANIFEST"

repo 1.0.1; git rm -q "$ROOT_MANIFEST"; commit change
expect fail "missing root manifest" main "$ROOT_MANIFEST: the file is missing"

repo 1.0.1; git rm -q "$ROOT_MANIFEST"; commit "no root manifest"
git switch -qc next; set_version 1.0.2; commit change
expect pass "root manifest that is new" change

repo 1.0.1
printf '{"metadata": {"version": "1.0.2"}}\n' > "$CURSOR_MARKET"; commit change
expect fail "one marketplace raised alone" main "the versions differ" "1.0.2  $CURSOR_MARKET"

repo 1.0.9; echo two > "$SKILL"; set_version 1.0.10; commit change
expect pass "1.0.10 is higher than 1.0.9" main

repo 1.0.2; echo two > "$SKILL"; set_version 1.0.1; commit change
expect fail "lower version" main 1.0.2

repo 1.0.1; printf '{"name": "testkube-skills"}\n' > "$CODEX"; commit change
expect fail "missing version" main "$CODEX: no version"

for version in 1.0 v1.0.2 1.0.2-rc.1 01.0.2; do
  repo 1.0.1; set_version "$version"; commit change
  expect fail "version $version is not X.Y.Z" main "$CODEX: version '$version' is not X.Y.Z"
done

repo 1.0.1; git rm -q "$CODEX"; commit change
expect fail "missing manifest" main "$CODEX: the file is missing"

repo 1.0.1; echo '{' > "$CODEX"; commit change
expect fail "manifest that is not JSON" main "$CODEX: not valid JSON"

repo 1.0.1; echo '[]' > "$CLAUDE_MARKET"; commit change
expect fail "manifest with the wrong shape" main "$CLAUDE_MARKET: no version"

repo 1.0.1; echo two > "$SKILL"; set_version 1.0.2; commit change
git switch -q main; echo three > "$PLUGIN/other.md"; set_version 1.0.2; commit other
git switch -q change
expect fail "version already used on main" main 1.0.2

repo 1.0.1; echo two > README.md; commit change
git switch -q main; echo two > "$SKILL"; set_version 1.0.2; commit other
git switch -q change
expect pass "branch behind a plugin change on main" main

repo 1.0.1
expect fail "comparison commit that does not exist" no-such-commit "cannot compare with no-such-commit"

repo 1.0.1; echo two > "$SKILL"; commit change; cd "$PLUGIN"
expect fail "run from a subdirectory" main "$SKILL"

repo 1.0.1; echo two > "$SKILL"; commit change
git update-ref refs/remotes/origin/main main
expect fail "origin/main is the default" "" "compared with origin/main" "$SKILL"

repo 1.0.1; printf '{"version": "1.0.3"}\n' > "$CODEX"; commit uneven
git switch -qc next; echo two > "$SKILL"; set_version 1.0.2; commit change
expect fail "lower than one version at the comparison commit" change "already has 1.0.3"

repo 1.0.1; set_version none; commit unreadable
git switch -qc next; echo two > "$SKILL"; set_version 1.0.2; commit change
expect fail "no version at the comparison commit" change "no version can be read at change"

cd "$TMP"
expect fail "outside a Git repository" main "not in a Git repository"

repo 1.0.1; echo two > "$SKILL"
expect fail "uncommitted plugin change" main "commit these first" "$SKILL"

repo 1.0.1; echo >> "$CLAUDE_MARKET"
expect fail "uncommitted marketplace change" main "commit these first" "$CLAUDE_MARKET"

repo 1.0.1; mkdir "$PLUGIN/new"; echo two > "$PLUGIN/new/file.md"
expect fail "untracked plugin file" main "commit these first" "$PLUGIN/new/file.md"

repo 1.0.1; echo two > "$SKILL"; set_version 1.0.2; commit first
git switch -q main; git switch -qc second
echo two > "$PLUGIN/other.md"; set_version 1.0.2; commit second
git switch -q main; git merge -q --no-ff -m "merge first" change
before="$(git rev-parse HEAD)"
git merge -q --no-ff -m "merge second" second
expect fail "two merges with the same version" "$before" "$PLUGIN/other.md" 1.0.2

echo
echo "$pass passed"
echo "$fail failed"
[ "$fail" = 0 ]
