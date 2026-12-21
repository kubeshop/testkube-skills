# Behavioural tests

These tests check what an agent does with a skill loaded, which the other checks in `tests/` cannot see. They use
[Harbor](https://github.com/harbor-framework/harbor), a framework for evaluating agents in sandbox containers.

Status: a spike with one task. It passes in Testkube with Codex on `openai/gpt-6.1-sol`: the agent reads the skill
that Harbor installs from `skills_dir` and writes a manifest the verifier accepts. Claude Code has not been tried.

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
ANTHROPIC_API_KEY=... tests/behavior/run.sh claude-code anthropic/<model>
```

It passes when the last line is `Quality gate PASSED`. Harbor exits `0` even when the agent fails a task, so the
script reads `jobs/behavior/result.json` and fails unless no trial errored and the mean reward is at least
`MIN_REWARD` (default `1.0`). `SAMPLES` sets the attempts per task. Each trial's trajectory and verifier output are
under `jobs/behavior/<task>__<id>/`.

Run with `oracle` after editing a task: a task whose own reference solution fails is a broken task.

## Running in Testkube

`testkube/skills-behavior.yaml` runs the same script as a TestWorkflow, following the
[Harbor example](https://docs.testkube.io/articles/examples/harbor-basic) in the Testkube docs.

```bash
testkube create testworkflow -f tests/behavior/testkube/skills-behavior.yaml
testkube run testworkflow skills-behavior --config ref=<branch> --config agent=oracle --config model= -f
testkube run testworkflow skills-behavior --config ref=<branch> -f      # codex, openai/gpt-6.1-sol
```

- The workflow clones this repository from GitHub at `ref`, so push the branch first.
- The step runs its own Docker daemon in a privileged container; the namespace must allow that.
- The agent's key comes from the `OPENAI_API_KEY` credential, which needs a Testkube Control Plane.
- Rewards are exported as custom metrics (`harbor_eval`), and the Harbor job folder is saved as artifacts.

## Adding a task

1. Copy an existing task folder and rename it `<skill>-<case>`.
2. Put the fixture under `environment/` and say what to do in `instruction.md`.
3. Write `tests/test.sh` so that every check is deterministic, and `solution/solve.sh` to satisfy it.
4. Run `tests/behavior/run.sh` with `oracle`, then with a real agent.
