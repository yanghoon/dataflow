#!/usr/bin/env bash
# DuckDB UI를 띄운다. 모든 카탈로그를 읽은 상태라 UI에서 <tier>.<system_type>.<table> 로 바로 조회한다.
#   pipeline/ui.sh   → 브라우저에서 http://localhost:4213 을 연다
# 작업 폴더는 이 스크립트의 폴더(WORKSPACE = pipeline/)다. 기본값과 .env 읽기는 _base.sh 에 있다.
# INIT_FILES → _catalog/*/*.sql 순서로 읽는다. view 는 allow_empty 라 아직 쓰지 않은 tier 도 만들어진다(ADR lakehouse/0008).
# 이 터미널의 DuckDB 프롬프트는 계속 입력을 받는다. 닫으면 UI도 끊긴다.
set -euo pipefail

WORKSPACE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=_base.sh
. "$WORKSPACE/_base.sh"

args=("${init_args[@]}")
for c in _catalog/*/*.sql; do
  args+=(-cmd ".read $c")
done
# 브라우저는 직접 연다(WSL 안에서는 브라우저를 열지 못한다)
args+=(-cmd "CALL start_ui_server();")

echo "DuckDB UI: http://localhost:4213"
exec duckdb "${args[@]}"
