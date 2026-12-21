#!/bin/bash
# Harbor copies this folder to /tests and runs test.sh in the agent's
# container (verifier environment_mode = "shared"). The reward is 1 or 0.
mkdir -p /logs/verifier
if python3 -I /tests/grade.py /app/test-manifest.json /skills/test-discovery/assets/manifest-schema.json; then
  echo 1 > /logs/verifier/reward.txt
else
  echo 0 > /logs/verifier/reward.txt
fi
