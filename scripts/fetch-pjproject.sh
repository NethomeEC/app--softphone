#!/usr/bin/env bash
# Descarga pjproject en la versión fijada a third_party/pjproject.
set -euo pipefail
PJPROJECT_VERSION="${PJPROJECT_VERSION:-2.18}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEST="$ROOT/third_party/pjproject"

if [[ -d "$DEST/.git" ]]; then
  current="$(git -C "$DEST" describe --tags --exact-match 2>/dev/null || true)"
  if [[ "$current" == "$PJPROJECT_VERSION" ]]; then
    echo "pjproject $PJPROJECT_VERSION ya presente"; exit 0
  fi
  echo "pjproject en $DEST es '$current', se esperaba $PJPROJECT_VERSION: bórralo y vuelve a ejecutar" >&2; exit 1
fi

git clone --depth 1 --branch "$PJPROJECT_VERSION" https://github.com/pjsip/pjproject.git "$DEST"
