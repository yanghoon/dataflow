#!/usr/bin/env bash
# Upload flows and Namespace files to Kestra namespace `dataflow.transform` (ADR gitops/0004).
#   flows/*.yml                 -> flows (create or update)
#   lakehouse/pipeline/         -> Namespace files pipeline/ (replaced; dot files are skipped)
#   config/lakehouse.env        -> Namespace file made from the Secret `kestra-secrets` and the values below
# The kestra-route release runs this after sync. Run it again after you change SQL or flows:
#   ./kestra/deploy.sh
# It uses the Kestra REST API with curl (kestractl is not needed). The cluster does not access Git.
#
# Environment (defaults are for the Local Cluster):
#   KESTRA_URL      http://kestra.localhost
#   K8S_NAMESPACE   kestra           (Secret kestra-secrets: S3 keys, basic-auth)
#   DATA_ROOT       s3://local
#   SOURCE_ROOT     s3://source
#   S3_ENDPOINT     http://s3.s3.svc.cluster.local:7070
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "${DIR}/../.." && pwd)"
PIPELINE_DIR="${REPO}/lakehouse/pipeline"

KESTRA_URL="${KESTRA_URL:-http://kestra.localhost}"
K8S_NAMESPACE="${K8S_NAMESPACE:-kestra}"
NS="dataflow.transform"
TENANT="main"
API="${KESTRA_URL%/}/api/v1/${TENANT}"

secret() {
  kubectl -n "${K8S_NAMESPACE}" get secret kestra-secrets -o "jsonpath={.data.$1}" | base64 -d
}
AUTH="$(secret ADMIN_USERNAME):$(secret ADMIN_PASSWORD)"
S3_ACCESS_KEY="$(secret S3_ACCESS_KEY)"
S3_SECRET_KEY="$(secret S3_SECRET_KEY)"

# curl with basic-auth. Fails on HTTP >= 400 and prints the body.
api() {
  local out code
  out="$(mktemp)"
  code="$(curl -sS -o "${out}" -w '%{http_code}' -u "${AUTH}" "$@")" || { rm -f "${out}"; return 1; }
  if [ "${code}" -ge 400 ]; then
    echo "HTTP ${code}: $*" >&2
    cat "${out}" >&2; echo >&2
    rm -f "${out}"
    return 1
  fi
  rm -f "${out}"
}

# 1. Wait until Kestra answers (first install: image pull and DB migration)
echo "Kestra: ${KESTRA_URL}"
for i in $(seq 1 60); do
  if curl -sf -o /dev/null -u "${AUTH}" "${API}/flows/search?size=1"; then
    break
  fi
  [ "${i}" -eq 60 ] && { echo "Kestra does not answer: ${KESTRA_URL}" >&2; exit 1; }
  sleep 5
done

# 2. Namespace files: replace pipeline/ with lakehouse/pipeline/
echo "Namespace files: ${NS} pipeline/ <- lakehouse/pipeline/"
curl -sS -o /dev/null -u "${AUTH}" -X DELETE "${API}/namespaces/${NS}/files?path=/pipeline" || true
count=0
while IFS= read -r -d '' f; do
  rel="${f#"${PIPELINE_DIR}"/}"
  api -X POST "${API}/namespaces/${NS}/files?path=/pipeline/${rel}" -F "fileContent=@${f}"
  count=$((count + 1))
done < <(find "${PIPELINE_DIR}" -type f ! -path '*/.*' -print0 | sort -z)
echo "  ${count} files"

# 3. Namespace file config/lakehouse.env. Values are not hidden in logs or the UI (ADR gitops/0004).
echo "Namespace file: ${NS} config/lakehouse.env"
envfile="$(mktemp)"
trap 'rm -f "${envfile}"' EXIT
cat > "${envfile}" <<ENV
# Made by gitops/kestra/deploy.sh. Do not edit in the UI: the next deploy replaces it.
DATA_ROOT=${DATA_ROOT:-s3://local}
SOURCE_ROOT=${SOURCE_ROOT:-s3://source}
INIT_FILES=_init/base.sql _init/s3.sql
S3_ENDPOINT=${S3_ENDPOINT:-http://s3.s3.svc.cluster.local:7070}
S3_ACCESS_KEY_ID=${S3_ACCESS_KEY}
S3_SECRET_KEY_ID=${S3_SECRET_KEY}
S3_REGION=us-east-1
S3_URL_STYLE=path
S3_USE_SSL=false
ENV
api -X POST "${API}/namespaces/${NS}/files?path=/config/lakehouse.env" -F "fileContent=@${envfile};filename=lakehouse.env"

# 4. Flows: pipeline first (jaffle_shop calls it)
for f in "${DIR}/flows/pipeline.yml" "${DIR}"/flows/*.yml; do
  id="$(awk '/^id:/{print $2; exit}' "${f}")"
  [ -n "${seen_ids:-}" ] && [[ " ${seen_ids} " == *" ${id} "* ]] && continue
  seen_ids="${seen_ids:-} ${id}"
  # PUT updates an existing flow; POST creates a new one.
  if curl -sf -o /dev/null -u "${AUTH}" "${API}/flows/${NS}/${id}"; then
    api -X PUT "${API}/flows/${NS}/${id}" -H 'Content-Type: application/x-yaml' --data-binary "@${f}"
    echo "flow updated: ${NS}.${id}"
  else
    api -X POST "${API}/flows" -H 'Content-Type: application/x-yaml' --data-binary "@${f}"
    echo "flow created: ${NS}.${id}"
  fi
done
echo "done"
