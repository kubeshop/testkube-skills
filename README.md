# Testkube Agent Skills

AI agent skills for [Testkube](https://testkube.io) — teach your AI agent how to
create, run, and debug test workflows on Kubernetes.

These skills follow the [Agent Skills](https://agentskills.io) open standard and
work with any compatible AI agent, including Claude Code, GitHub Copilot, and
VS Code agent mode.

## Skills

### testkube

**Use when:** the user mentions Testkube and no more specific skill covers the task —
"what is Testkube?", "where are the docs for X?", "how do triggers work?" — or when
they ask to run tests somewhere local execution can't reach ("run my k6 tests against
staging", "run this suite on a schedule"), even without naming Testkube.

The general entry point. Explains what Testkube is, the Control Plane vs OSS
standalone topologies, and the core concepts (TestWorkflow, templates, executions,
agents, triggers, webhooks, expressions). Carries a verified index of
[docs.testkube.io](https://docs.testkube.io) links, CLI orientation, and decision
trees that route to the specialist skills below.

> Orients and routes — it does NOT install anything, author YAML, or run executions
> itself. For anything no skill covers (webhooks, triggers, integrations), it routes
> to the docs and `testkube ... --help` rather than guessing. And when the tests
> should simply be run locally, it says so and stops rather than steering you onto
> a cluster.

### installing-testkube-cli

**Use when:** the Testkube CLI is missing (`testkube: command not found`),
before running any skill that shells out to `testkube`, or when a specific CLI
version is required.

Installs, upgrades, or verifies the Testkube CLI (`testkube` / `tk` /
`kubectl-testkube`) on Linux, macOS, and Windows through Homebrew, APT (pinned),
or Chocolatey (pinned). Never downloads install scripts or binaries itself —
with no supported package manager, it hands off to the user.

> Checks for an existing installation first and reuses it, and installs only
> after confirming with the user — never reinstalls a working CLI.

### installing-testkube-oss-agent

**Use when:** you need a local Testkube OSS environment for testing and none is
running yet.

Sets up a local Testkube OSS standalone agent: checks prerequisites, creates a
cluster (k3d by default when a fresh local one is needed), and deploys the agent
into the `testkube` namespace. Standalone mode is CLI-driven (no dashboard).

> Detects an existing Testkube agent in the current cluster of any type
> (minikube, kind, k3d, remote) first and reuses it; installs missing pieces only
> after confirming each step with the user.

### test-discovery

**Use when:** a repository has been cloned locally and you need to know what
tests exist, what framework runs them, and what command executes them.

Walks a repo, detects language and framework from marker files (config,
manifest, lock files) and content signals, and groups findings into suites.
Every suite carries evidence + confidence, resolved framework version from lock
files, and a suggested container image. Handles polyglot monorepos, reports
ambiguity via `needs_input`, and never executes any test or install command.

> Emits one of two formats from the same walk: a **JSON manifest** for programs
> (the `testworkflow-author` skill, cloud-api ingestion, CI) and a
> **Markdown report** for a person to read — which also opens cleanly in any
> plain-text editor. JSON is the default; Markdown is emitted when the
> invocation asks for it or the output path ends in `.md`.

Output contract: single document to stdout — JSON by default (matching
[`plugins/testkube-skills/skills/test-discovery/assets/manifest-schema.json`](./plugins/testkube-skills/skills/test-discovery/assets/manifest-schema.json)),
or Markdown on request.

### testworkflow-author

**Use when:** creating a TestWorkflow YAML file, choosing step types, or writing
test workflow configuration.

Creates and validates Testkube TestWorkflow YAML files. Covers shell steps,
container run steps, execute composition, templates, services, artifacts, config
parameters, and cron triggers. Reads lock files to determine exact dependency
versions and matches container images to resolved versions. Validates every
workflow against the CRD schema before completion.

> Includes 31 worked examples covering Playwright, Cypress, k6, Go, JMeter,
> Postman, Selenium, Gradle, Maven, Artillery, Locust, Robot Framework, and
> more.

### testworkflow-runner

**Use when:** a TestWorkflow has been authored and needs to be executed, or a
previous execution failed and needs diagnosis.

Runs TestWorkflow executions, reads logs, and diagnoses failures. Covers the
full execution lifecycle: create, run, monitor, log retrieval, artifact download,
and root cause analysis. Includes a failure pattern reference table with exit
codes, symptoms, and recommended fixes.

> Does NOT edit workflow YAML — if the diagnosis indicates a configuration
> problem, it reports findings for `testworkflow-author` to fix.

## How they work together

`testkube` is the **entry point** — it explains the platform and routes to the right
specialist. The other five fall into two groups: **setup** (get a working CLI +
environment) and the **core chain** (discover → author → run).

```
                   testkube
            (orientation + routing)
                       │
    ┌──────────────────┴──────────────────┐
    ▼                                     ▼
  SETUP                              CORE CHAIN
  ─────                              ──────────

installing-testkube-cli        test-discovery         testworkflow-author        testworkflow-runner
        │                            │                        │                          │
        │ install / verify CLI       │ walk repo, emit        │ write + validate YAML    │ run + diagnose
        ▼                            │ test-manifest.json     │                          │
installing-testkube-oss-agent        │                        │                          │
        │ spin up an environment     ▼                        ▼                          ▼
        │ to run against      test-manifest.json ─────►  workflow.yaml ──────────►  execution logs
        │                                                                                 │
        └──────────── prerequisites for ────────────► the core chain                     ▼
                                                                                   root cause report
```

Start with `testkube` when you don't yet know which skill you need — it identifies the
task and hands off. From there, first get the tooling ready — `installing-testkube-cli` ensures the `testkube`
command exists, and `installing-testkube-oss-agent` gives you an environment to
run against (skip it if you already have a Testkube Cloud or OSS environment).
Then the core chain runs: discovery reports what tests exist, authoring turns
that into a runnable TestWorkflow, and the runner executes it and reports back.

## Installation

### Claude Code

Run these inside Claude Code:

```
/plugin marketplace add kubeshop/testkube-skills
/plugin install testkube-skills@testkube-skills
```

Skills are then invoked as `/testkube-skills:testkube`,
`/testkube-skills:installing-testkube-cli`,
`/testkube-skills:installing-testkube-oss-agent`,
`/testkube-skills:test-discovery`,
`/testkube-skills:testworkflow-author`, and
`/testkube-skills:testworkflow-runner`, or auto-loaded when relevant.

Each plugin has its own version. To get a newer one later, run this in your terminal, then restart Claude Code:

```bash
claude plugin update testkube-skills@testkube-skills
```

To update automatically instead, run `/plugin`, open the **Marketplaces** tab, select
`testkube-skills` and turn on auto-update. It is off by default.

### Codex

Run these in your terminal:

```bash
codex plugin marketplace add kubeshop/testkube-skills
codex plugin add testkube-skills@testkube-skills
```

### Grok Build (formerly Cursor)

For Grok Build in the terminal:

```bash
grok plugin marketplace add kubeshop/testkube-skills
grok plugin install testkube-skills --trust
```

`--trust` confirms that you trust this repository. Without it, the install stops and asks for it.

For the desktop app, follow the
[Grok Build plugin guide](https://docs.grok.com/build/agents-window/reference/plugins). This repo
ships the manifests the app reads: `.cursor-plugin/marketplace.json` and
`plugins/testkube-skills/.cursor-plugin/plugin.json`.

### VS Code / GitHub Copilot

You need [GitHub CLI](https://cli.github.com) 2.94.0 or later, signed in with `gh auth login`.
Run this from the root of the project you want the skills in:

```bash
gh skill install kubeshop/testkube-skills --all --dir .github/skills
```

### Copy the skills yourself

If you can't use the commands above, clone this repo and copy the skill directories to your
agent's skills folder.

**Claude Code**, from the root of the clone:
```bash
mkdir -p ~/.claude/skills
cp -r plugins/testkube-skills/skills/testkube ~/.claude/skills/
cp -r plugins/testkube-skills/skills/installing-testkube-cli ~/.claude/skills/
cp -r plugins/testkube-skills/skills/installing-testkube-oss-agent ~/.claude/skills/
cp -r plugins/testkube-skills/skills/test-discovery ~/.claude/skills/
cp -r plugins/testkube-skills/skills/testworkflow-author ~/.claude/skills/
cp -r plugins/testkube-skills/skills/testworkflow-runner ~/.claude/skills/
```

**VS Code / GitHub Copilot**, from the root of your project, with `SKILLS` set to where you cloned this repo:
```bash
SKILLS="/path/to/testkube-skills/plugins/testkube-skills/skills"
mkdir -p .github/skills
cp -r "$SKILLS/testkube" .github/skills/
cp -r "$SKILLS/installing-testkube-cli" .github/skills/
cp -r "$SKILLS/installing-testkube-oss-agent" .github/skills/
cp -r "$SKILLS/test-discovery" .github/skills/
cp -r "$SKILLS/testworkflow-author" .github/skills/
cp -r "$SKILLS/testworkflow-runner" .github/skills/
```

## Usage

Invoke a skill directly:

```
/testkube What is Testkube and where do I start?
/installing-testkube-cli Install the Testkube CLI if it isn't already present
/installing-testkube-oss-agent Spin up a local OSS Testkube environment
/test-discovery Analyze the repository at /path/to/repo
/testworkflow-author Create a Playwright workflow for the login page
/testworkflow-runner Run the workflow and diagnose any failures
```

Or let the AI agent load them automatically — it matches your request to the
skill description and loads the relevant skill on demand.

## Prerequisites

- Testkube CLI installed — the `installing-testkube-cli` skill will install it if it isn't already present (or install it manually per the [install docs](https://docs.testkube.io/articles/install))
- If using Testkube Cloud, authenticate with `testkube login`
- Access to a Testkube environment (open source or cloud) — the `installing-testkube-oss-agent` skill can spin up a local OSS one
- An AI agent that supports the [Agent Skills](https://agentskills.io) standard
