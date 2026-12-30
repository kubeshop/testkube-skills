---
name: verifying-changes
description: "Verify a pushed commit with Testkube: run the repository's required Test Workflows on the branch head and report the verdict with a link to each run. Use when the user asks to verify their change, commit, push or branch with Testkube, or to check whether a pushed commit passes. Does not fix code, push without asking, install anything or log in. For running or authoring a single TestWorkflow, use the testworkflow skills instead."
---

# verifying-changes

Testkube verifies a commit that is already on GitHub: it runs the required Test Workflows of the connected repository on
it and answers with a verdict (`passed`, `failed` or `partly_verified`). Nothing local is uploaded.

This skill uses only the two tools of the `testkube` server that the `testkube-quality` plugin starts:

| Tool | In Claude Code |
|------|----------------|
| `verify_commit` | `mcp__plugin_testkube-quality_testkube__verify_commit` |
| `get_commit_verification` | `mcp__plugin_testkube-quality_testkube__get_commit_verification` |

In Codex and Grok Build they are the tools of the plugin's `testkube` server, which offers only these two. A `testkube`
server the user added by hand is not it: don't call its tools.

## The Core Loop

1. **Ready?** Look for the two tools, including deferred ones. If they are there, go to step 2. If not, find out why:
   ```bash
   command -v testkube
   testkube version
   testkube mcp serve --help    # must list --tools
   testkube get context
   ```
   - No CLI: point the user to the `installing-testkube-cli` skill of the `testkube-skills` plugin, or to
     https://docs.testkube.io/articles/install/cli.
   - No `--tools` flag: the CLI is too old, so the server didn't start. Ask the user to upgrade it.
   - The context isn't a cloud context with an Organization and an Environment: verification needs Testkube Cloud or an
     on-prem Control Plane. Ask the user to run `testkube login`.

   Then ask the user to restart the plugin's server (in Claude Code, `/mcp`), and stop. If none of these is the cause,
   the server's error in `/mcp` names it.
2. **Collect the inputs.**
   ```bash
   git status --porcelain
   git rev-parse HEAD                       # the full 40-character SHA
   git branch --show-current                # empty means a detached HEAD
   git config "branch.<branch>.remote"      # usually origin
   git config "branch.<branch>.merge"       # refs/heads/<upstream branch>
   git remote get-url <remote>              # gives owner/name
   git ls-remote <remote> "refs/heads/<upstream branch>"
   ```
   All of these must hold:
   - The working tree is clean. Otherwise say that uncommitted changes aren't part of the verification, and let the
     user decide what to commit.
   - `HEAD` is on a branch.
   - The repository is on GitHub. Verification doesn't support GitLab or other hosts yet: say so and stop.
   - The branch has an upstream, and the SHA that `ls-remote` prints equals `HEAD`. Otherwise offer to push, and push
     only after the user says yes. Never force-push for a verification.

   Pass `repository` as `owner/name` only, never a URL that may carry a token.
3. **Start.** Tell the user the repository, branch and commit, then call `verify_commit` with `repository`, `branch`
   (the upstream branch) and `commit`. Add `prompt` only when the user named something specific to check. A second
   call for the same branch cancels the first verification: say so before you make one. The answer's first line is
   `Verification <taskId>`.
4. **Wait.** Pick one path.

   **Claude Code, when `get_commit_verification` is already allowed.** Check the permission rules:
   ```bash
   ROOT="$(git rev-parse --show-toplevel)"
   grep -n "mcp__plugin_testkube-quality_testkube" "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/settings.json" \
     "$ROOT/.claude/settings.json" "$ROOT/.claude/settings.local.json" 2>/dev/null
   ```
   Read each file that matches, to see which list the rule is in. It is allowed when `permissions.allow` has the tool's full name, `mcp__plugin_testkube-quality_testkube` or
   `mcp__plugin_testkube-quality_testkube__*`, and no `deny` or `ask` rule matches it. Then start the
   `testkube-quality:verification-watcher` agent in the background with the taskId, tell the user it reports when the
   verification is done, and don't poll yourself. Its report arrives as a completion notification.

   **Otherwise, when you can't tell, and always in Codex and Grok Build,** poll here. A background agent's permission
   prompt for every poll would interrupt the user. Call `get_commit_verification` with the `taskId` and `waitSeconds`
   `"300"` in Claude Code, or `"45"` in Codex and Grok Build so a call ends before the client's tool timeout. Repeat
   while the answer says `Still running.`. A verification ends within 3 hours.

   If the watcher stops while the verification is still running, or fails, poll here.
5. **Report** what the tool answered:
   - the verdict (`passed`, `failed` or `partly_verified`) and the reason;
   - the commit;
   - each run with its status and link, and any findings.

   An answer without a verdict is not a pass. Say that there is no verdict and repeat its status message, for example
   that a newer request replaced it or that the turn did not end in time.

## When a call is refused

Show the refusal's own text, then give the next step. Match on the text, not on a status code.

| The text says | Next step |
|---------------|-----------|
| `an API token is not a person` | Ask the user to run `testkube login`, which signs in through the browser, then restart the server |
| `can't use verification over A2A` | Ask an Environment admin for the Run role. With an API token, also run `testkube login` |
| `401`, or asks for `testkube login` | Ask the user to run `testkube login`, then restart the server |
| `Verification isn't available here` | Check `testkube get context`; otherwise an admin has to turn verification on |
| `The branch moved` | Go back to step 2 and verify the new head |
| `Push it, then send again` | Offer to push, then go back to step 2 |
| `isn't connected to this Environment`, `has no Test Bundle yet`, `no required workflows` | The user does what the message says in the Testkube dashboard: connect the repository in the Environment's settings, or mark workflows as required in the repository's settings |
| `Testkube can't read` | Follow the steps in the message to give the Testkube GitHub App access |
| `not available for GitLab` | Stop: verification doesn't support GitLab yet |
| AI is turned off or paused, an AI limit is reached, sessions or tokens used up | An Organization admin checks the AI settings and limits |
| `it has no Sandbox that is running` | The user opens the repository's Test Bundle in the dashboard |

For any other refusal, show it as it is.

## Rules

1. **MUST use only the plugin's own tools.** Never call another Testkube server's tools, or the CLI, to verify.
2. **MUST call `verify_commit` only when the user asked for a verification,** and from the main conversation, never
   from a subagent, so the user approves it with the commit in front of them.
3. **MUST verify the pushed branch head.** The full SHA, equal to what `ls-remote` prints.
4. **MUST NOT push, commit or force-push without asking.**
5. **MUST NOT install anything, log in or change the CLI context.** Tell the user the command to run.
6. **MUST NOT fix code.** Report the result; change code only if the user then asks.
7. **MUST NOT report a pass without a `passed` verdict.** A finished run is not a verdict.
8. **MUST give every run's link** that the answer has.
