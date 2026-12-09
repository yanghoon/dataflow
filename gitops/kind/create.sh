#!/usr/bin/env bash
# Create the Local Cluster `dataflow` and map the Registry Address
# `registry.localhost:10500` to the in-cluster registry (ADR gitops/0003).
# On this Mac the name already resolves to 127.0.0.1 -> kind -> zot.
# On the node it would resolve to the node itself, so containerd maps it here.
set -euo pipefail

CLUSTER_NAME="dataflow"
NODE="${CLUSTER_NAME}-control-plane"
REGISTRY_ADDRESS="registry.localhost:10500"
REGISTRY_ENDPOINT="http://${NODE}:30500"
DIR="$(cd "$(dirname "$0")" && pwd)"
LAKEHOUSE_DIR="$(cd "${DIR}/../../lakehouse" && pwd)"

if kind get clusters | grep -qx "${CLUSTER_NAME}"; then
  echo "cluster ${CLUSTER_NAME} already exists"
else
  # extraMounts need the folders to exist and an absolute path.
  mkdir -p "${LAKEHOUSE_DIR}/source" "${LAKEHOUSE_DIR}/s3-local"
  CONFIG="$(mktemp)"
  trap 'rm -f "${CONFIG}"' EXIT
  sed "s|@LAKEHOUSE_DIR@|${LAKEHOUSE_DIR}|g" "${DIR}/cluster.yaml" > "${CONFIG}"
  kind create cluster --config "${CONFIG}"
fi

# containerd only accepts an http registry through hosts.toml.
docker exec "${NODE}" mkdir -p "/etc/containerd/certs.d/${REGISTRY_ADDRESS}"
docker exec -i "${NODE}" sh -c "cat > /etc/containerd/certs.d/${REGISTRY_ADDRESS}/hosts.toml" <<TOML
server = "${REGISTRY_ENDPOINT}"

[host."${REGISTRY_ENDPOINT}"]
  capabilities = ["pull", "resolve"]
TOML

kubectl config use-context "kind-${CLUSTER_NAME}" >/dev/null
echo "cluster ${CLUSTER_NAME} ready: ${REGISTRY_ADDRESS} -> ${REGISTRY_ENDPOINT}"
echo "lakehouse mounts: ${LAKEHOUSE_DIR}/{source,s3-local}"
