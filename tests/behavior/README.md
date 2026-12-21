# Behavioural tests

These tests check what an agent does with a skill loaded, which the other checks in `tests/` cannot see. They use
[Harbor](https://github.com/harbor-framework/harbor), a framework for evaluating agents in sandbox containers.

Status: a spike with two tasks, both for `test-discovery`: a single Playwright suite, and Playwright plus a k6
script that only its imports give away. Both pass in Testkube with Codex on `openai/gpt-6.1-sol` and with Claude Code on
`anthropic/claude-sonnet-5-5`: each agent loads the skill that Harbor installs from `skills_dir` and writes a
manifest the verifier accepts. That is one trial per task and agent, not a pass rate.

## How a task works

Each folder under `tasks/` is one Harbor task:

| File | Purpose |
| --- | --- |
| `instruction.md` | The request the agent is given. |
| `environment/Dockerfile` | The sandbox: the fixture the agent works on, plus the skills at `/skills`. |
| `task.toml` | Timeouts, and `skills_dir = "/skills"`, which makes Harbor install the skills for the agent. |
| `tests/test.sh` | The verifier. Runs in the same container after the agent and writes a reward of `1` or `0`. |
| `solution/solve.sh` | A reference answer for Harbor's `oracle` agent, to prove the verifier accepts a correct result. |

`run.sh` copies `plugins/testkube-skills/skills` into every task's `environment/skills` before Harbor builds the
images, so the skills under test are the ones in the checkout. The copies are ignored by git.

## Running locally

Needs `bash`, `docker`, `jq` and the Harbor CLI (`uv tool install harbor`).

```bash
tests/behavior/run.sh                                  # oracle: no API key, checks the tasks themselves
OPENAI_API_KEY=... tests/behavior/run.sh codex openai/gpt-6.1-sol
ANTHROPIC_API_KEY=... tests/behavior/run.sh claude-code anthropic/claude-sonnet-5-5
```

It passes when the last line is `Quality gate PASSED`. Harbor exits `0` even when the agent fails a task, so the
script reads `jobs/behavior/result.json` and fails unless no trial errored and the mean reward is at least
`MIN_REWARD` (default `1.0`). `SAMPLES` sets the attempts per task. Each trial's trajectory and verifier output are
under `jobs/behavior/<task>__<id>/`.

The script also writes `jobs/behavior/junit.xml` (`junit.py`): one test suite per trial, with a `reward` test case and
one test case for each `PASS: ...` or `FAIL: ...` line the task's verifier printed.

Run with `oracle` after editing a task: a task whose own reference solution fails is a broken task.

## Running in Testkube

`testkube/skills-behavior.yaml` runs the same script as a TestWorkflow, following the
[Harbor example](https://docs.testkube.io/articles/examples/harbor-basic) in the Testkube docs.

```bash
testkube create testworkflow -f tests/behavior/testkube/skills-behavior.yaml
testkube run testworkflow skills-behavior --config ref=<branch> --config agent=oracle --config model= -f
testkube run testworkflow skills-behavior --config ref=<branch> -f      # codex, openai/gpt-6.1-sol
testkube run testworkflow skills-behavior --config ref=<branch> --config agent=claude-code --config model=anthropic/claude-sonnet-5-5 -f
```

- The workflow clones this repository from GitHub at `ref`, so push the branch first.
- The step runs its own Docker daemon in a privileged container; the namespace must allow that.
- The agents' keys come from the `OPENAI_API_KEY` and `ANTHROPIC_API_KEY` credentials, which need a Testkube Control
  Plane. The workflow references both, so create both even to run one agent.
- Rewards are exported as custom metrics (`harbor_eval`), and the Harbor job folder is saved as artifacts. It
  includes `junit.xml`, which Testkube reads as a JUnit report.

## Adding a task

1. Copy an existing task folder and rename it `<skill>-<case>`.
2. Put the fixture under `environment/` and say what to do in `instruction.md`.
3. Write `tests/test.sh` so that every check is deterministic, and `solution/solve.sh` to satisfy it. Print one
   `PASS: <check>` or `FAIL: <check>` line per check, so each shows up in the JUnit report.
4. Run `tests/behavior/run.sh` with `oracle`, then with a real agent.
