#!/usr/bin/env bash
# Descarga (shallow, tag fijado) las fuentes de las dependencias nativas en third_party/src.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
source "$ROOT/scripts/versions.env"
SRC="$ROOT/third_party/src"
mkdir -p "$SRC"

fetch() { # nombre url tag
  local dir="$SRC/$1"
  if [[ -d "$dir/.git" ]]; then
    [[ "$(git -C "$dir" describe --tags --exact-match 2>/dev/null)" == "$3" ]] && return 0
    echo "$dir no está en $3: bórralo y reintenta" >&2; exit 1
  fi
  git -c advice.detachedHead=false clone -q --depth 1 --branch "$3" "$2" "$dir"
}

fetch openssl https://github.com/openssl/openssl.git "openssl-$OPENSSL_VERSION"
fetch opus https://github.com/xiph/opus.git "v$OPUS_VERSION"
fetch re https://github.com/baresip/re.git "v$LIBRE_VERSION"
fetch baresip https://github.com/baresip/baresip.git "v$BARESIP_VERSION"
