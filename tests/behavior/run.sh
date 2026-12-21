#!/usr/bin/env bash
#
# Behavioural tests: run every Harbor task under tests/behavior/tasks against
# the skills in this checkout, then fail unless the mean reward is high enough.
#
# Each task gives an agent an instruction in a sandbox container that has the
# skills installed, then a verifier script scores what the agent left behind
# with a reward of 1 or 0. See tests/behavior/README.md.
#
# Usage: tests/behavior/run.sh [agent] [model]
#   agent   a Harbor agent (default: oracle, which runs each task's reference
#           solution and needs no API key; use codex or claude-code for real runs)
#   model   provider/model for that agent, e.g. openai/gpt-6.1-sol
#
# Environment:
#   MIN_REWARD  lowest acceptable mean reward (default 1.0)
#   SAMPLES     attempts per task (default 1)
#
# Dependencies: bash, docker, jq, python3, and the harbor CLI (`uv tool install harbor`).
# A real agent also needs its API key in the environment (OPENAI_API_KEY for
# codex, ANTHROPIC_API_KEY for claude-code).

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILLS="$(cd "$HERE/../../plugins/testkube-skills/skills" && pwd)"
AGENT="${1:-oracle}"
MODEL="${2:-}"
MIN_REWARD="${MIN_REWARD:-1.0}"
SAMPLES="${SAMPLES:-1}"

# A task's image can only copy files from its own environment/ folder, so give
# each one a fresh copy of the skills in this checkout. The copies are ignored
# by git.
for task in "$HERE"/tasks/*/; do
  rm -rf "${task}environment/skills"
  cp -R "$SKILLS" "${task}environment/skills"
done

cd "$HERE"
rm -rf jobs/behavior
args=(run -p tasks -a "$AGENT" -o jobs --job-name behavior -k "$SAMPLES" --yes)
[ -n "$MODEL" ] && args+=(-m "$MODEL")

# Harbor exits 0 even when an agent fails a task, so the gate below decides.
set +e
harbor "${args[@]}"
echo "harbor exit code: $?"
set -e

result="jobs/behavior/result.json"
[ -f "$result" ] || { echo "Quality gate FAILED: no $result"; exit 1; }

# A JUnit report of the same results, for Testkube and other tools that read it.
python3 junit.py jobs/behavior jobs/behavior/junit.xml || echo "WARN: no JUnit report written"

if jq -e --argjson min "$MIN_REWARD" \
     '.stats.evals | to_entries[0].value | .n_errors == 0 and .metrics[0].mean >= $min' \
     "$result" >/dev/null; then
  echo "Quality gate PASSED (mean reward >= $MIN_REWARD, no errors)"
else
  echo "Quality gate FAILED (mean reward < $MIN_REWARD, or a trial errored)"
  jq '.stats.evals' "$result"
  exit 1
fi
