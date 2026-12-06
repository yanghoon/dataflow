#!/usr/bin/env bash
# Create the Local Cluster `dataflow` and map the Registry Address
# `registry.localhost:5000` to the in-cluster registry (ADR gitops/0003).
# On this Mac the name already resolves to 127.0.0.1 -> kind -> zot.
# On the node it would resolve to the node itself, so containerd maps it here.
set -euo pipefail

CLUSTER_NAME="dataflow"
NODE="${CLUSTER_NAME}-control-plane"
REGISTRY_ADDRESS="registry.localhost:5000"
REGISTRY_ENDPOINT="http://${NODE}:30500"
DIR="$(cd "$(dirname "$0")" && pwd)"

if kind get clusters | grep -qx "${CLUSTER_NAME}"; then
  echo "cluster ${CLUSTER_NAME} already exists"
else
  kind create cluster --config "${DIR}/cluster.yaml"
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
