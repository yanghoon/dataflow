#!/usr/bin/env bash
# Build the connector image and push it to the Local Cluster registry
# (Local Registry Push, ADR gitops/0003).
#   Push Address: localhost:5000  (this Mac -> kind -> zot)
#   Pull Address: registry.local  (cluster and Airbyte UI)
# Before the first push: docker login localhost:5000 -u admin
set -euo pipefail

PUSH_ADDRESS="${PUSH_ADDRESS:-localhost:5000}"
PULL_ADDRESS="${PULL_ADDRESS:-registry.local}"
REPOSITORY="airbyte/source-gerrit-custom"
TAG="${TAG:-0.0.1}"

cd "$(dirname "$0")"

docker build \
  --build-arg PIP_INDEX_URL="${PIP_INDEX_URL:-}" \
  --build-arg PIP_TRUSTED_HOST="${PIP_TRUSTED_HOST:-}" \
  -t "${PUSH_ADDRESS}/${REPOSITORY}:${TAG}" .

docker push "${PUSH_ADDRESS}/${REPOSITORY}:${TAG}"

echo
echo "Pushed. Register this image in the Airbyte UI:"
echo "  Docker repository name: ${PULL_ADDRESS}/${REPOSITORY}"
echo "  Docker image tag:       ${TAG}"
