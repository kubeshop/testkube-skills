# markdown format

## Markdown golden example (equivalent to the JSON golden example in `SKILL.md`)

When emitting markdown, follow this exact section structure. Every JSON field maps to a bullet or section header; do not skip fields. Use fenced code blocks for commands. Never emit JSON when in markdown mode.

```markdown
# Test Discovery Report

- **Status**: success
- **Schema version**: 1
- **Skill**: test-discovery/0.1.0
- **Agent**: pi/<version>

## Repository

- **Path**: /data/repo
- **Revision**: abc123

## Discovery

- **Started**: 2026-07-01T15:00:00Z
- **Finished**: 2026-07-01T15:00:07Z

## Suites

### go-unit (confidence 0.95)

- **Framework**: go-testify
- **Language**: go
- **Working dir**: /data/repo
- **Config file**: (none)
- **Test files count**: 10
- **Test command**: `go test ./...`
- **Install command**: `go mod download`
- **Version**: 1.22 (manifest_pinned)
- **Suggested image**: `golang:1.22-alpine`
- **Template hint**: (none)
- **Env vars**: `DATABASE_URL`, `JWT_SECRET`, `REDIS_URL`
- **Artifacts hint**: `coverage.out`

**Evidence**:

- go.mod at repo root with go 1.22 directive
- github.com/stretchr/testify v1.9.0 in go.sum
- 10 files matching `*_test.go` across `internal/`, `pkg/`
- env vars via `os.Getenv(...)` referenced in test files

### web-vitest (confidence 0.95)

... (same shape as above; one section per suite)

## Warnings

- (none)
```

For alternate statuses in markdown:

- `no_tests_found`: no `## Suites` section; add `## Checked` with `Total files`, `Languages detected`, and `Reasons` fields
- `needs_input`: no `## Suites`; add `## Needs Input` with `Reason`, `Message`, and `Context` (structured bullet list)
- `error`: no `## Suites`; add `## Error` with `Code` and `Message`

All markdown outputs MUST include the top-level `Status`, `Schema version`, `Skill`, `Agent` bullets. Same required fields per suite as the JSON schema.
