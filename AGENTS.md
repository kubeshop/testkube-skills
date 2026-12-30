# Working with Testkube Skills (testkube-skills)

The public source of the Testkube agent skills, in the [Agent Skills](https://agentskills.io) format, published as plugins under `plugins/` for Claude Code, Codex and Grok Build (formerly Cursor).

Owner: `@kubeshop/testkube-backend`, the team that owns testkube-cloud-api. This repository has no CODEOWNERS file, so nothing assigns reviewers automatically.

## 1. Verifying a change

Users install these skills into their own agents, so a skill change ships to customers. Treat a `SKILL.md` like product code.

**Everywhere** (a developer host or a sandbox; each needs `bash` and `python3`):

| Command | Run it | Passes when |
| --- | --- | --- |
| `bash tests/skill-frontmatter/run.sh` | after editing any skill | the last line is `0 failed` |
| `bash tests/plugin-version/run.sh` | after committing a change to `plugins/` or a manifest; run `git fetch origin` first | the last line is `0 failed` |
| `bash tests/plugin-version/test.sh` | after editing `tests/plugin-version/` | the last line is `0 failed` |
| `claude plugin validate --strict .`, then the same on each `plugins/<plugin>/` | after editing a manifest; needs the Claude Code CLI, 2.1.281 or later | every run exits 0 |
| `bash tests/docs-index/run.sh` | after editing the docs index in the `testkube` skill; needs network | `== summary: <n> passed, 0 failed, <k> warnings ==` |
| `tests/testworkflow-author-json-mode/run.sh` | after editing `testworkflow-author` or `test-discovery` | `== summary: <n> passed, 0 failed ==` |

- `skill-frontmatter` checks every skill's `name` against its directory and the Agent Skills rules, keeps `description` within the 1024-character limit, and checks that `agents/openai.yaml` invokes the skill by name. It runs in CI. The `testkube` skill's description is already near the limit.
- `plugin-version` compares your last commit with `origin/main`. It checks each plugin on its own, and fails when a plugin changed without a higher version, when a plugin's version fields are missing, not `X.Y.Z` or different from each other, or when a plugin was removed. A new plugin needs no raise. It runs in CI.
- `docs-index` checks every `docs.testkube.io` URL the `testkube` skill cites. It fails on a 404 and on a redirect stub, and only warns (`WARN`) when a page is missing from the sitemap.
- The JSON-mode tests use `jsonschema` and the `testkube` CLI when present, and need no network and no secrets. They are not in CI, so run them yourself. The `testkube --dry-run` step is advisory (`ADVISORY` or `SKIP` lines): it needs a reachable Testkube context, and a failure there is not a YAML defect.
- Beyond the frontmatter, nothing checks a skill's instructions. Read the changed `SKILL.md` as the agent will see it, and try the skill in an agent on a task its `description` claims (section 7).

## 2. Never do these

- **Do not write a skill that installs anything or changes a cluster without asking first, or that invents credentials.** A skill runs inside someone else's agent, on their machine. Keep to the pattern the setup skills follow: find what exists and reuse it, then confirm each step before acting.
- **Do not change anything in a plugin's folder under `plugins/` without raising that plugin's version.** Agents keep an installed plugin until its version changes, so users who already have it would never get the change.
- **Do not change the version in one manifest only.** A plugin's three `plugin.json` files and its Claude and Grok Build marketplace entries move together, and Grok Build's `metadata.version` moves with `testkube-skills`.
- **Do not fix a shared file in the runspace copy in `testkube-cloud-api`.** Change it here; the copy there follows the pinned commit, and its `cloud-skills-drift` check fails when the two differ.
- **Do not add a docs URL that redirects.** `docs-index` fails on it, and a failed Monday run opens an issue.

## 3. Reproducing a bug

A skill bug is an agent doing the wrong thing with the skill loaded.

- **Load your checkout, not the published plugin.** Copy the skill folder from `plugins/<plugin>/skills/<name>` into the agent's skills folder (section 7), then invoke it with `/<name>` and the request that misbehaved. Keep the request on the task its `description` claims, since the `description` is what the agent matches against.
- **JSON mode of `testworkflow-author`:** `tests/testworkflow-author-json-mode/` holds the fixtures. `input.example.json` is an authoring request; `output.example.json` and `output.needs-input.example.json` are the `success` and `needs_input` envelopes; `compose.discovery-input.json` is a four-suite `test-discovery` manifest and `compose.output.example.json` the orchestrator built from it. Its `README.md` lists the five checks. Add a fixture or a check that fails, then fix the skill.
- **A broken docs link in the `testkube` skill:** `bash tests/docs-index/run.sh` names the URL, and for a redirect stub it prints the target to replace it with.
- **`test-discovery` output:** `plugins/testkube-skills/skills/test-discovery/examples/` holds sample manifests (an empty repository, a single Playwright suite, a polyglot monorepo, an ambiguous `needs_input` case). Compare a bad manifest with them and with `assets/manifest-schema.json`.

## 4. Repository map

Nothing in this repository is generated; every file is edited by hand.

- `plugins/<plugin>/skills/<name>/` holds one skill:
  - `SKILL.md`, with `name` and `description` frontmatter.
  - `agents/openai.yaml`, the Codex display metadata (`display_name`, `short_description`, `default_prompt`).
  - Optional `references/` (loaded on demand), `assets/` (schemas and templates) and `examples/`.
- `plugins/testkube-quality/` also ships `.mcp.json`, the `testkube mcp serve` server limited to `verify_commit` and `get_commit_verification`, and `claude-agents/`, the Claude Code runner agent. Only the Claude manifest points at that folder; it is not named `agents/`, which Grok Build loads by itself. The server's `--tools` list and the skill use the same two names; the runner's `tools` has both, and it verifies only the commit the main conversation gives it.
- Plugin manifests:
  - Per plugin: `plugins/<plugin>/.claude-plugin/plugin.json`, `.codex-plugin/plugin.json` and `.cursor-plugin/plugin.json`. The Codex one also carries the `interface` block and the icons in `plugins/<plugin>/assets/`.
  - Marketplaces at the repository root: `.claude-plugin/marketplace.json`, `.agents/plugins/marketplace.json` (Codex) and `.cursor-plugin/marketplace.json` (Grok Build).
- `tests/skill-frontmatter/run.sh` checks every skill's frontmatter; `tests/docs-index/run.sh` checks the docs index; `tests/plugin-version/run.sh` checks each plugin's versions; `tests/testworkflow-author-json-mode/` holds the JSON-mode contract tests and their fixtures.
- `.github/workflows/skill-frontmatter.yml`, `.github/workflows/docs-index.yml` and `.github/workflows/plugin-version.yml` are the three workflows (section 6).
- `README.md` is the user-facing description of every skill. `CLAUDE.md` points at this file.

### Other places that carry these skills

- `kubeshop/testkube-cloud-api` carries `testworkflow-author`, `testworkflow-runner` and `test-discovery` in `js/packages/runspace-controller/skills/`, adapted to the runspace's tools (editing a workflow through `edit_workflow` instead of writing YAML). The files they share with this repository, mostly the schemas, examples and references, are listed in its `shared-skills.txt` with a pinned commit of this repository, and its `cloud-skills-drift` check fails when a copy differs. A change here reaches the runspace only when someone moves that pin and syncs the copies there; the adapted `SKILL.md` files are not copies and stay separate.
- `kubeshop/testkube-docs` links to the docs index: its `AGENTS.md` asks for a fix here when a docs slug is renamed.

## 5. Conventions reviewers enforce

### Frontmatter and metadata

- The `name` must match the folder name.
- The `description` is what an agent matches a request against, so it states when to use the skill and what it does not do.
- Every skill needs an `agents/openai.yaml`.

### Keeping the files in step

- Adding, removing or renaming a skill: update `README.md` (its section, the diagram, the copy commands and the `/<plugin>:<name>` list), and the plugin descriptions and Codex `longDescription` that count or name the skills.
- Changing what a skill does: keep its `description` and its README section in step.
- Keep each plugin's version the same in its three `plugin.json` files and in its entries in the Claude and Grok Build `marketplace.json` files, and raise it in all of them in every pull request that changes that plugin's folder. Grok Build's `metadata.version` carries the `testkube-skills` version. The Codex marketplace carries no version.
- Before merging a plugin change, update its branch from `main` and wait for `plugin-version` to pass again. Two pull requests that pick the same version merge without a conflict, and users never get the second one. If your version is taken, use the next one.
- The `testkube` skill keeps a curated index of `docs.testkube.io` URLs. Add a URL only after checking that it resolves to a canonical page, not to a redirect stub (see the comment in `tests/docs-index/run.sh`).

### Pull requests

Titles use [Conventional Commits](https://www.conventionalcommits.org/): `feat:`, `fix:`, `docs:`, `chore:` and so on, for example `fix: verify the Helm repository URL before reusing it`. No check enforces it.

## 6. Pull request checks and the MCP tools

There are no Testkube quality-loop workflows for this repository, so no Testkube MCP steps apply. There are three GitHub Actions.

`.github/workflows/skill-frontmatter.yml` runs `bash tests/skill-frontmatter/run.sh` on pull requests and pushes to `main` that touch any skill, the check or the workflow, and by hand (`workflow_dispatch`).

`.github/workflows/docs-index.yml`:

- It runs `bash tests/docs-index/run.sh` on pull requests and pushes to `main` that touch `plugins/testkube-skills/skills/testkube/SKILL.md`, `tests/docs-index/` or the workflow itself, weekly on Mondays, and by hand (`workflow_dispatch`).
- A failed Monday run opens an issue, or comments on the open one, instead of failing into a log nobody reads.

`.github/workflows/plugin-version.yml`:

- It runs `bash tests/plugin-version/test.sh` and `bash tests/plugin-version/run.sh` on every pull request and every push to `main`.
- Its `validate` job runs `claude plugin validate --strict` on the root marketplace and on each plugin, with a pinned Claude Code.
- A failure of the `plugin-version` job on `main` opens an issue, or comments on the open one. If a plugin change merged without a higher version, fix it with a pull request that raises all the versions of that plugin; a later passing run does not mean it is fixed.

GitHub Copilot code review also runs on pull requests. It is not a file in `.github/workflows`.

## 7. Skills and starting a component

The short path to trying a change: copy the skill folder from `plugins/<plugin>/skills/<name>` into your agent's skills folder and invoke it with a request its `description` claims ("Trying a skill locally" below has each agent's folder). There is no service to start.

### The skills

| Skill | Does |
| --- | --- |
| `testkube` | Orientation and routing: explains Testkube, indexes the docs, routes to the others. Installs and runs nothing. |
| `installing-testkube-cli` | Installs, upgrades or verifies the `testkube` CLI, reusing a working one. |
| `installing-testkube-oss-agent` | Sets up a local OSS standalone agent (k3d by default), reusing an existing one. |
| `test-discovery` | Walks a cloned repository and reports its tests as a JSON manifest or a Markdown report. Runs nothing. |
| `testworkflow-author` | Writes and validates TestWorkflow YAML, with an optional JSON mode. |
| `testworkflow-runner` | Runs TestWorkflows, reads logs and diagnoses failures. Does not edit YAML. |
| `verifying-changes` | In the `testkube-quality` plugin: verifies a pushed commit with Testkube and reports the verdict and runs. Does not fix code, push without asking, install or log in. |

`README.md` describes each one and how they chain: `testkube` routes, the two setup skills get a CLI and an environment ready, and the core chain runs discover, author, run.

### Trying a skill locally

Load the skills into an agent, as `README.md` describes:

- **Claude Code:** `cp -r plugins/<plugin>/skills/<name> ~/.claude/skills/`, then `/<name> <request>`. A published plugin installs with `/plugin marketplace add kubeshop/testkube-skills` and `/plugin install <plugin>@testkube-skills`, and its skills are `/<plugin>:<name>`; that installs what is published, not your branch.
- **VS Code / GitHub Copilot:** copy the folder into `.github/skills/`.
- **Codex:** from a clone, enable the plugin with the `/plugins` UI. Codex reads `.agents/plugins/marketplace.json` and `plugins/<plugin>/.codex-plugin/plugin.json`, and caches plugins under `~/.codex/plugins/cache/testkube-skills/<plugin>/local/`.
- **Grok Build (formerly Cursor):** point Grok Build at this repository's marketplace, `.cursor-plugin/marketplace.json`.

The skills that shell out need the Testkube CLI and, to run anything, a Testkube environment; `installing-testkube-cli` and `installing-testkube-oss-agent` provide both.
