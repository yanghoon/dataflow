#!/usr/bin/env bash
# DuckDB CLI와 확장을 dist/ 에 준비한다. 이미 있으면 받지 않는다(에어갭에서는 dist/ 를 옮겨 두고 실행한다).
# compose 의 duckdb-init 서비스가 Kestra 공식 이미지 안에서 실행한다(glibc 가 같아 받은 CLI가 Kestra 에서 그대로 돈다).
#   dist/bin/duckdb                          CLI
#   $HOME/.duckdb/extensions/v<버전>/linux_<아키텍처>/   확장(compose 가 dist/extensions 를 이 경로에 마운트한다)
# 환경 변수: DUCKDB_VERSION(기본 2.0.0), DUCKDB_ARCH(기본 자동), DUCKDB_EXTENSIONS(기본 "httpfs postgres")
set -euo pipefail

version="${DUCKDB_VERSION:-2.0.0}"
exts="${DUCKDB_EXTENSIONS:-httpfs postgres}"
arch="${DUCKDB_ARCH:-}"
if [ -z "$arch" ]; then
  case "$(uname -m)" in
    x86_64) arch=amd64 ;;
    aarch64 | arm64) arch=arm64 ;;
    *) echo "아키텍처를 모른다: $(uname -m). DUCKDB_ARCH 를 준다" >&2; exit 2 ;;
  esac
fi

dist="$(cd "$(dirname "$0")" && pwd)/dist"
cli="$dist/bin/duckdb"
mkdir -p "$dist/bin" "$HOME/.duckdb/extensions"

# 1. CLI: 같은 버전이 있으면 받지 않는다
have=""
[ -x "$cli" ] && have="$("$cli" --version 2>/dev/null | awk '/^v[0-9]/{print $1; exit}')"
if [ "$have" = "v$version" ]; then
  echo "CLI 있음: $have"
else
  url="https://github.com/duckdb/duckdb/releases/download/v$version/duckdb-cli-linux-$arch.tar.gz"
  echo "CLI 받기: v$version linux_$arch (지금: ${have:-없음})"
  tmp="$(mktemp -d)"
  if ! curl -fsSL --connect-timeout 10 "$url" -o "$tmp/cli.tar.gz"; then
    echo "CLI를 받지 못했다: $url" >&2
    echo "에어갭이면 dist/bin/duckdb (v$version) 를 미리 옮겨 둔다" >&2
    exit 1
  fi
  tar -xzf "$tmp/cli.tar.gz" -C "$tmp"
  install -m 755 "$tmp/duckdb" "$cli"
  rm -rf "$tmp"
  echo "CLI 받음: $("$cli" --version | awk '/^v[0-9]/{print $1; exit}')"
fi

# 2. 확장: 설치된 것은 건너뛴다(별칭도 본다. 예: postgres = postgres_scanner). 이 조회는 망에 접속하지 않는다
missing=()
for e in $exts; do
  n="$("$cli" -noheader -list -c "SELECT count(*) FROM duckdb_extensions() WHERE installed AND (extension_name = '$e' OR list_contains(aliases, '$e'));")"
  if [ "$n" = "1" ]; then
    echo "확장 있음: $e"
  else
    missing+=("$e")
  fi
done
for e in "${missing[@]}"; do
  echo "확장 받기: $e"
  if ! "$cli" -bail -c "INSTALL $e;" >/dev/null; then
    echo "확장을 받지 못했다: $e" >&2
    echo "에어갭이면 dist/extensions/v$version/linux_$arch/ 를 미리 옮겨 둔다" >&2
    exit 1
  fi
done

# 3. 확인: 모든 확장을 LOAD 한다(망 없이 된다)
loads=""
for e in $exts; do loads+="LOAD $e; "; done
"$cli" -bail -c "$loads"
echo "확인 끝: duckdb v$version linux_$arch, 확장 [$exts] LOAD 됨"
