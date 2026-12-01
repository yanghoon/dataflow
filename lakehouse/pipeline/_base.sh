# run.sh, ui.sh 가 source 한다. 단독으로 실행하지 않는다.
# 부르기 전에 WORKSPACE(이 파일이 있는 pipeline/ 의 절대 경로)를 정한다.
# 하는 일: ENV_FILE 을 읽고, 비어 있는 키에 기본값을 채우고, 작업 폴더를 WORKSPACE 로 바꾸고, init_args 를 만든다.

# ---- 기본값: 스크립트가 쓰는 변수만 둔다. SQL 변수의 기본값은 _init/base.sql 에 있다 ----
DEFAULT_ENV_FILE="$WORKSPACE/.env"     # 읽을 설정 파일
DEFAULT_INIT_FILES="_init/base.sql"    # 먼저 읽을 초기화 파일(공백으로 나눔, WORKSPACE 기준)
# ------------------------------------------------------------------------------------------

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

# ENV_FILE 의 상대 경로는 호출한 셸의 폴더 기준이다. cd 전에 절대 경로로 바꾼다
env_file="${ENV_FILE:-$DEFAULT_ENV_FILE}"
[[ "$env_file" == /* ]] || env_file="$PWD/$env_file"

cd "$WORKSPACE"
load_env "$env_file"
: "${INIT_FILES:=$DEFAULT_INIT_FILES}"   # .env 와 셸에 없을 때만 기본값

read -ra inits <<< "$INIT_FILES"
init_args=()
for i in "${inits[@]}"; do
  init_args+=(-cmd ".read $i")
done
