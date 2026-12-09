#!/usr/bin/env bash
# Build the connector image and push it to the Local Cluster registry
# (Local Registry Push, ADR gitops/0003).
# The Registry Address registry.localhost:10500 is the same for push and for
# the Airbyte UI. Before the first push: docker login registry.localhost:10500 -u admin
set -euo pipefail

REGISTRY_ADDRESS="${REGISTRY_ADDRESS:-registry.localhost:10500}"
REPOSITORY="airbyte/source-gerrit-custom"
TAG="${TAG:-0.0.1}"

cd "$(dirname "$0")"

docker build \
  --build-arg PIP_INDEX_URL="${PIP_INDEX_URL:-}" \
  --build-arg PIP_TRUSTED_HOST="${PIP_TRUSTED_HOST:-}" \
  -t "${REGISTRY_ADDRESS}/${REPOSITORY}:${TAG}" .

docker push "${REGISTRY_ADDRESS}/${REPOSITORY}:${TAG}"

echo
echo "Pushed. Register this image in the Airbyte UI:"
echo "  Docker repository name: ${REGISTRY_ADDRESS}/${REPOSITORY}"
echo "  Docker image tag:       ${TAG}"
