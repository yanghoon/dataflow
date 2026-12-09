#!/usr/bin/env bash
# Build the DuckDB image and push it to the Local Registry (Local Registry Push, ADR gitops/0004).
# Run once before `helmfile -f kestra/helmfile.yaml.gotmpl sync`, and again after you change the Dockerfile.
#   docker login registry.localhost:10500 -u admin    # once
#   ./kestra/duckdb/push.sh
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
REGISTRY="${REGISTRY:-registry.localhost:10500}"
VERSION="${DUCKDB_VERSION:-2.0.0}"
IMAGE="${REGISTRY}/kestra/duckdb-dist:${VERSION}"

# Build for the node's architecture (kind runs on this Mac's Docker).
docker build --build-arg "DUCKDB_VERSION=${VERSION}" -t "${IMAGE}" "${DIR}"
docker push "${IMAGE}"
echo "pushed ${IMAGE}"
