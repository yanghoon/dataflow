#!/usr/bin/env bash
# DuckDB UI를 띄운다. 모든 카탈로그를 읽은 상태라 UI에서 <tier>.<system_type>.<표>() 로 바로 조회한다.
#   pipeline/ui.sh   → 브라우저에서 http://localhost:4213 을 연다
# 작업 폴더는 lakehouse/ 다. ENV_FILE(기본: 이 스크립트 옆의 .env)이 있으면 읽고, INIT_FILES(기본 pipeline/_init/base.sql) → _catalog/*/*.sql 순서로 읽는다.
# 이 터미널의 DuckDB 프롬프트는 계속 입력을 받는다. 닫으면 UI도 끊긴다.
set -euo pipefail

# .env 의 KEY=VALUE 줄을 export 한다. 셸에 값이 있는 키는 건너뛴다(셸 값이 이긴다)
load_env() {
  local key value
  [ -f "$1" ] || return 0
  while IFS='=' read -r key value || [ -n "$key" ]; do
    case "$key" in ''|'#'*) continue ;; esac   # 빈 줄, 주석 줄
    value="${value#\"}"; value="${value%\"}"   # 앞뒤 큰따옴표를 뗀다
    if [ -z "${!key:-}" ]; then
      export "$key=$value"
    fi
  done < "$1"
}

# ENV_FILE 이 없으면 이 스크립트 옆의 .env 를 읽는다. 상대 경로는 호출한 셸의 폴더 기준이다
env_file="${ENV_FILE:-$(dirname "$0")/.env}"
[[ "$env_file" == /* ]] || env_file="$PWD/$env_file"

cd "$(dirname "$0")/.."
load_env "$env_file"

read -ra inits <<< "${INIT_FILES:-pipeline/_init/base.sql}"
args=()
for i in "${inits[@]}"; do
  args+=(-cmd ".read $i")
done
for c in pipeline/_catalog/*/*.sql; do
  args+=(-cmd ".read $c")
done
# 브라우저는 직접 연다(WSL 안에서는 브라우저를 열지 못한다)
args+=(-cmd "CALL start_ui_server();")

echo "DuckDB UI: http://localhost:4213"
exec duckdb "${args[@]}"
