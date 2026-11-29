#!/usr/bin/env bash
# 받은 SQL 파일을 받은 순서대로 DuckDB CLI로 실행한다. 파일 목록은 셸 와일드카드로 준다.
#   pipeline/run.sh pipeline/jaffle_shop/*.sql                     정기 실행(_sample/ 은 골라지지 않는다)
#   pipeline/run.sh pipeline/jaffle_shop/2*.sql                    실버만
#   pipeline/run.sh pipeline/jaffle_shop/_sample/0*.sql pipeline/jaffle_shop/*.sql pipeline/jaffle_shop/_sample/9*.sql   로컬 시험
# 작업 폴더는 lakehouse/ 다. ENV_FILE(기본: 이 스크립트 옆의 .env)이 있으면 읽고, INIT_FILES(공백으로 나눔, 기본 pipeline/_init/base.sql)를 먼저 읽는다.
set -euo pipefail

if [ $# -eq 0 ]; then
  echo "사용: $0 <SQL 파일>..." >&2
  exit 2
fi

# 와일드카드는 호출한 셸의 폴더에서 풀렸으므로, cd 하기 전에 절대 경로로 바꾼다
files=()
for f in "$@"; do
  if [ ! -f "$f" ]; then
    echo "파일 없음: $f" >&2
    exit 2
  fi
  files+=("$(cd "$(dirname "$f")" && pwd)/$(basename "$f")")
done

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
init_args=()
for i in "${inits[@]}"; do
  init_args+=(-cmd ".read $i")
done

for f in "${files[@]}"; do
  printf '\n== %s\n' "${f#"$PWD"/}"   # 앞 단계 출력이 줄바꿈 없이 끝나도 머리줄이 새 줄에서 시작하게 한다
  duckdb -bail "${init_args[@]}" < "$f"
done
