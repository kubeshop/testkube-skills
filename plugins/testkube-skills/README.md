# Testkube Skills

Skills that teach an AI coding agent to work with [Testkube](https://testkube.io), which runs tests on Kubernetes. The agent can find the tests in a repository, turn them into Testkube workflows, run them and explain failures.

## Skills

| Skill | What it does |
| --- | --- |
| `testkube` | Explains Testkube, finds the right documentation and points to the other skills. |
| `installing-testkube-cli` | Installs, upgrades or checks the Testkube command line tool. |
| `installing-testkube-oss-agent` | Sets up a local open source Testkube environment, or reuses one that is already running. |
| `test-discovery` | Lists the tests in a repository, with their frameworks and the commands that run them. |
| `testworkflow-author` | Writes and validates TestWorkflow YAML. |
| `testworkflow-runner` | Runs a TestWorkflow, reads its logs and explains failures. |

## Example requests

- "What tests are in this repository, and how do they run?"
- "Create a Testkube workflow for the Playwright tests in `e2e/`."
- "Run the workflow and tell me why it failed."
- "Set up a local Testkube environment I can test against."

## Install

In Claude Code:

```
/plugin marketplace add kubeshop/testkube-skills
/plugin install testkube-skills@testkube-skills
```

For other agents, see the [installation guide](https://github.com/kubeshop/testkube-skills#installation).

## What the plugin runs, sends and fetches

The plugin contains instructions, examples and schemas. It has no hooks, background processes or MCP servers. Your agent runs the commands below when a skill calls for them.

- **Setup:** the two `installing-*` skills reuse what you already have and ask before they install, change or remove anything.
  - They can install the Testkube CLI through Homebrew, APT or Chocolatey. On Ubuntu and Debian this uses `sudo`, and also installs `gnupg` and `wget`.
  - They can install what a local environment needs: `kubectl` and Helm through your system's package manager, and k3d through Homebrew or Chocolatey.
  - They can add Testkube's package sources: `repo.testkube.io` with its signing key, `chocolatey.kubeshop.io` and `kubeshop.github.io/helm-charts`.
  - They can create a local k3d cluster in Docker, switch your `kubectl` context, and deploy Testkube to a cluster with the Testkube CLI or Helm.
  - They can remove Testkube again, and delete a cluster they created. If an earlier setup got stuck, they can stop leftover `testkube init` processes and uninstall or roll back the Helm release.
- **Documentation:** the `testkube` skill fetches pages from `docs.testkube.io`. It can also run `testkube` help commands and `kubectl explain`, which reads from your current cluster.
- **Test discovery:** `test-discovery` reads the repository, sometimes with read-only commands such as `find` and `cat`. It doesn't run your tests or install anything. It writes a report file only if you give it a path.
- **Workflows:** `testworkflow-author` writes YAML files in your project. It and `testworkflow-runner` use your `testkube` CLI, which sends workflows to the Testkube environment it is connected to. The runner starts runs there, reads their logs and can download their artifacts.
  - If your project has no lock file, `testworkflow-author` may run the project's install command, such as `npm install`, to see which versions it gets. That downloads packages, can run their install scripts and writes files in your project.
  - For Playwright, it may check `mcr.microsoft.com` for image tags.
  - The command reference in both skills also covers updating, stopping and deleting workflows, including deleting all of them. Stopping and deleting are not part of either skill's normal steps.

The skills use the environment and sign-in your `testkube` CLI already has. See [Testkube telemetry](https://docs.testkube.io/articles/telemetry) for the usage data Testkube itself collects.

## Requirements

- An agent that supports [Agent Skills](https://agentskills.io).
- The Testkube CLI and a Testkube environment, to validate and run workflows. The two `installing-*` skills can set up both.

## License and support

MIT licensed. Report a problem in [GitHub issues](https://github.com/kubeshop/testkube-skills/issues) or write to support@testkube.io.
