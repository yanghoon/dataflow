#!/usr/bin/env bash
# Create the Local Cluster `dataflow` and map the Pull Address `registry.local`
# to the in-cluster registry (ADR gitops/0003).
set -euo pipefail

CLUSTER_NAME="dataflow"
NODE="${CLUSTER_NAME}-control-plane"
PULL_ADDRESS="registry.local"
REGISTRY_ENDPOINT="http://${NODE}:30500"
DIR="$(cd "$(dirname "$0")" && pwd)"

if kind get clusters | grep -qx "${CLUSTER_NAME}"; then
  echo "cluster ${CLUSTER_NAME} already exists"
else
  kind create cluster --config "${DIR}/cluster.yaml"
fi

# containerd only accepts an http registry through hosts.toml.
docker exec "${NODE}" mkdir -p "/etc/containerd/certs.d/${PULL_ADDRESS}"
docker exec -i "${NODE}" sh -c "cat > /etc/containerd/certs.d/${PULL_ADDRESS}/hosts.toml" <<TOML
server = "${REGISTRY_ENDPOINT}"

[host."${REGISTRY_ENDPOINT}"]
  capabilities = ["pull", "resolve"]
TOML

kubectl config use-context "kind-${CLUSTER_NAME}" >/dev/null
echo "cluster ${CLUSTER_NAME} ready: ${PULL_ADDRESS} -> ${REGISTRY_ENDPOINT}"
