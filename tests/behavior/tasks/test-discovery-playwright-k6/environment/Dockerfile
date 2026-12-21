FROM node:22-bookworm-slim

# The agent CLI is installed by Harbor with npm; python3-jsonschema is for the
# verifier, which runs in this same container.
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl git python3 python3-jsonschema ripgrep \
 && rm -rf /var/lib/apt/lists/*

COPY skills/ /skills/
COPY repo/ /app/repo/

WORKDIR /app
