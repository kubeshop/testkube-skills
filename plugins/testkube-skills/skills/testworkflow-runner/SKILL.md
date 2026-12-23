---
name: testworkflow-runner
description: "Run, monitor, and diagnose Testkube TestWorkflow executions. Use when a TestWorkflow has been authored and needs to be executed, or when a previous execution failed and needs diagnosis. Names the Testkube environment it is about to create and run the workflow in and waits for the user's go-ahead first. Reports execution results and root causes — does NOT edit workflow YAML."
---

# testworkflow-runner

Run a TestWorkflow, read execution logs, and diagnose failures. This skill handles the execution lifecycle AFTER the
workflow YAML has been written and validated by `testworkflow-author`.

This skill does NOT edit workflow YAML. If the diagnosis indicates a workflow configuration problem (wrong image,
missing step, incorrect command), report it — the fix belongs to `testworkflow-author`, and the user (or the agent that called this skill) decides
whether to apply it.

## The Core Loop

1. **Review context** — check what earlier steps in the conversation established (workflow file path, image chosen,
   install/run commands, known issues).
2. **Check where it will run** — creating and running a workflow changes a Testkube environment, so find out which
   one before touching it (both commands are read-only):
   ```bash
   testkube version                      # current context, namespace, and the server it reaches
   testkube get testworkflow <name>      # does a workflow with this name already exist there?
   ```
   Tell the user which context / organization / environment / namespace the workflow will be created and run in.
   **Wait for their go-ahead** unless they have already asked, in this conversation, for this workflow to run in that
   environment (Rule 5).

   If a workflow of that name already exists there, replacing it is a **separate approval** (Rule 6): a request to run
   in an environment does not cover overwriting a saved definition, which can drop its schedule or change what later
   runs execute. Say that it exists and will be replaced by the local file, and wait — unless the user already
   approved replacing it, or it is the workflow this conversation created earlier and is now re-running after a fix.
   If they decline, ask whether to run the existing workflow as it is or to use a different name.
3. **Create and run the workflow** — create (or update) the workflow and start an execution. Use a blocking run so
   the command returns only when the execution completes:
   ```bash
   testkube create testworkflow --update -f testworkflow.yaml
   testkube run testworkflow <name> -f
   ```
   The default file path is `testworkflow.yaml`, the file `testworkflow-author` writes; pass the actual path if the
   workflow was written to a different location. `--update` replaces a workflow of the same name, so a re-run after a
   fix does not fail with "already exists"; pass it only when no such workflow exists yet or its replacement was
   approved in step 2. The `-f` flag on `run` streams output and blocks until the execution
   reaches a terminal state (passed, failed, aborted).
4. **If failed, get logs** — use `--logs-only` to read just the execution logs. Filter by step or grep for error
   patterns:
   ```bash
   testkube get testworkflowexecution <execution-id> --logs-only
   ```
5. **Get execution details** — for full status, step results, and duration:
   ```bash
   testkube get testworkflowexecution <execution-id>
   ```
6. **Diagnose** — identify root cause using the Failure Patterns below.
7. **Report your diagnosis** — include workflow name, execution ID, status, exit code, and root cause with a
   recommendation.

## Rules

1. **MUST read the full execution logs before diagnosing.** Never guess the failure cause from the status alone. The
   error message in the logs is the source of truth.
2. **MUST report the EXACT error message from logs.** Copy the relevant error text verbatim — do not paraphrase or
   summarize it.
3. **MUST check the exit code.** Exit code 127 = command not found (missing dependency or wrong PATH). Exit code 1 =
   test assertion failure. Exit code 137 = OOMKilled.
4. **MUST NOT edit the workflow YAML.** Report what needs to change — re-authoring is `testworkflow-author`'s job.
5. **MUST know the target environment, and have the user's go-ahead for it, before creating or running anything.**
   `testkube create` and `testkube run` act on whatever context the CLI currently points at, which may be a shared or
   production environment rather than the local one the user has in mind. Name the target and wait, unless the user
   already asked for this workflow to run there. Reading logs and execution details needs no confirmation.
6. **MUST get separate approval before replacing an existing workflow.** Permission to run in an environment is not
   permission to overwrite a definition already saved there. Check with `testkube get testworkflow <name>` first, and
   use `--update` on an existing workflow only once the user has approved replacing it, or when it is the one this
   conversation created.

## CLI Commands

| Command                                          | Purpose                                                              |
| ------------------------------------------------ | -------------------------------------------------------------------- |
| `testkube version`                               | Show the current context, namespace, and server                      |
| `testkube create testworkflow --update -f <file>` | Create a workflow from a YAML file, replacing one of the same name  |
| `testkube run testworkflow <name> -f`            | Run a workflow, stream output, block until completion                |
| `testkube get testworkflowexecution <id>`        | Get execution status, step results, duration, and artifact listing   |
| `testkube get testworkflowexecution <id> --logs-only` | Fetch execution logs (supports `--tail`, `--grep`, `--step`)    |
| `testkube download artifacts <id>`               | Download artifacts from an execution                                 |
| `testkube download artifacts <id> --mask '.*\.xml$'` | Download only JUnit XML artifacts                               |

Full CLI reference: `references/cli-reference.md`.

## Failure Patterns

| Symptom                                          | Exit Code | Root Cause                                                                                 | Recommendation                                                                                              |
| ------------------------------------------------ | --------- | ------------------------------------------------------------------------------------------ | ----------------------------------------------------------------------------------------------------------- |
| `command not found`                              | 127       | Binary not on PATH — missing `npm ci`/install step, or using bare command instead of `npx` | Add install step, use `npx <tool>`                                                                          |
| `Executable doesn't exist at /ms-playwright/...` | 1         | Playwright image version doesn't match installed package version                           | Match image tag to lock file version                                                                        |
| `Please update docker image as well`             | 1         | Playwright explicitly says image/package mismatch                                          | Use the version it suggests                                                                                 |
| `OOMKilled`                                      | 137       | Container exceeded memory limit                                                            | Increase `resources.limits.memory`                                                                          |
| `ImagePullBackOff` / `ErrImagePull`              | —         | Image name wrong or registry unreachable                                                   | Verify image exists on registry                                                                             |
| `DeadlineExceeded`                               | —         | Workflow or step timed out                                                                 | Increase `activeDeadlineSeconds`                                                                            |
| `CrashLoopBackOff`                               | —         | Container crashes on startup                                                               | Check `command`/`args` or image entrypoint                                                                  |
| Non-zero exit with test output                   | 1         | Test assertion failures (actual test bugs)                                                 | Tests ran correctly but found failures — this is expected behavior, report as test failure not config issue |

## Interpreting Exit Codes

- **Exit 0**: All tests passed
- **Exit 1**: Test failures (assertions) OR general error
- **Exit 127**: Command not found — the binary doesn't exist in PATH
- **Exit 137**: OOMKilled (SIGKILL from kernel)
- **Exit 143**: SIGTERM (timeout, graceful shutdown)

When exit code is 127, the fix is ALWAYS about dependency installation or PATH — never about the test code itself.

## Reference Index

| Reference                      | When to Load                                | Status    |
| ------------------------------ | ------------------------------------------- | --------- |
| `references/analysis-guide.md` | When needing detailed diagnostic procedures | Available |
| `references/cli-reference.md`  | When needing full CLI flags for run/get     | Available |
