#!/bin/bash
# The reference answer, for Harbor's `oracle` agent. It proves the verifier
# accepts a correct manifest without spending a model call.
cat > /app/test-manifest.json <<'JSON'
{
  "schemaVersion": 1,
  "status": "success",
  "repository": { "path": "/app/repo", "revision": null },
  "discovery": {
    "startedAt": "2026-01-01T00:00:00Z",
    "finishedAt": "2026-01-01T00:00:05Z",
    "agent": "oracle/0",
    "skill": "test-discovery/0.1.0"
  },
  "suites": [
    {
      "name": "e2e-playwright",
      "framework": "playwright",
      "language": "typescript",
      "workingDir": "/app/repo",
      "configFile": "/app/repo/playwright.config.ts",
      "testFiles": ["/app/repo/tests/checkout.spec.ts", "/app/repo/tests/login.spec.ts"],
      "testFilesCount": 2,
      "testCommand": "npm test",
      "installCommand": "npm ci",
      "version": "1.49.1",
      "versionSource": "lock",
      "suggestedImage": "mcr.microsoft.com/playwright:v1.49.1-noble",
      "templateHint": "official/playwright/v1",
      "envVars": ["BASE_URL", "TEST_USER"],
      "artifactsHint": ["playwright-report/**", "test-results/**"],
      "confidence": 0.95,
      "evidence": [
        "playwright.config.ts at repo root",
        "@playwright/test@1.49.1 in package-lock.json",
        "2 *.spec.ts files under tests/"
      ]
    },
    {
      "name": "perf-k6",
      "framework": "k6",
      "language": "javascript",
      "workingDir": "/app/repo/perf",
      "configFile": null,
      "testFiles": ["/app/repo/perf/checkout-load.js"],
      "testFilesCount": 1,
      "testCommand": "k6 run /app/repo/perf/checkout-load.js",
      "installCommand": null,
      "version": null,
      "versionSource": "not_found",
      "suggestedImage": "grafana/k6:0.49.0",
      "templateHint": "official/k6/v1",
      "envVars": ["TARGET_URL", "VUS"],
      "artifactsHint": [],
      "confidence": 0.75,
      "evidence": [
        "perf/checkout-load.js imports from 'k6/http' and 'k6'",
        "__ENV.TARGET_URL and __ENV.VUS referenced in the script"
      ]
    }
  ],
  "warnings": []
}
JSON
